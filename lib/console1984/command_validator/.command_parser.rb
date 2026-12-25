# Naming class with dot so that it doesn't get loaded eagerly by Zeitwerk. We want to load
# only when a console session is started.
Console1984.require_ruby_parser_dependencies

class Console1984::CommandValidator::CommandParser < ::Parser::AST::Processor
  include AST::Processor::Mixin
  include Console1984::Freezeable

  def initialize
    @constants = []
    @declared_classes_or_modules = []
    @constant_assignments = []
  end

  # We define accessors to define lists without duplicates. We are not using a +SortedSet+ because we want
  # to mutate strings in the list while the processing is happening. And we don't use metaprogramming to define the
  # accessors to prevent having problems with freezable and its instance_variable* protection.

  def constants
    @constants.uniq
  end

  def declared_classes_or_modules
    @declared_classes_or_modules.uniq
  end

  def constant_assignments
    @constant_assignments.uniq
  end

  def on_class(node)
    super
    const_declaration, _, _ = *node
    constant = extract_constants(const_declaration).first
    @declared_classes_or_modules << constant if constant.present?
  end

  alias_method :on_module, :on_class

  # Blocks using the implicit +it+ parameter (Ruby 3.4+). Prism's parser translation emits
  # +itblock+ nodes, which have the same shape as +numblock+ nodes, but
  # +Parser::AST::Processor+ doesn't handle them yet.
  alias_method :on_itblock, :on_numblock

  def on_const(node)
    super
    name, const_name = *node
    const_name = const_name.to_s.dup
    last_constant = @constants.last

    if name.nil? || (name && name.type == :cbase) # cbase = leading ::
      if last_constant&.end_with?("::")
        last_constant << const_name
      else
        @constants << const_name
      end
    elsif last_constant
      last_constant << "::#{const_name}"
    end
  end

  def on_casgn(node)
    super
    _, _, value_node = *node
    @constant_assignments.push(*extract_constants(value_node))
  end

  # Node types without a handler would otherwise be skipped with all their children, hiding
  # any constant inside them. Visit their children so new syntax can't hide constants.
  def handler_missing(node)
    node.children.each do |child|
      process(child) if child.is_a?(::AST::Node)
    end

    nil
  end

  private
    def extract_constants(node)
      self.class.new.tap do |processor|
        processor.process(node)
      end.constants
    end
end
