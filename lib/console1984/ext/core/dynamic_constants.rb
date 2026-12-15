# Validates constants that user commands load dynamically, by name, against the forbidden lists
# in +config/protections.yml+.
#
# To validate a constant name, we validate a command declaring a class with it. That checks it
# against +forbidden_reopening+ (Console1984::CommandValidator::ForbiddenReopeningValidation) and,
# since the declaration references the constant, against +forbidden_constant_reference+
# (Console1984::CommandValidator::ForbiddenConstantReferenceValidation), honoring protected mode.
#
# These are module functions, not methods mixed into +Module+ or +String+, so that a class or
# module defining a method with the same name can't replace them.
module Console1984::Ext::Core::DynamicConstants
  include Console1984::Freezeable
  self.prevent_instance_data_manipulation_after_freezing = false

  extend self

  # Returns +name+ as a plain +String+ when it is a +Symbol+ or converts to a +String+, so that the
  # name we validate is the name Ruby loads. Ruby converts names with +to_str+; a user object could
  # return a different name from +to_s+. Returns +name+ untouched otherwise, for Ruby to reject.
  def plain_name(name)
    if ::Symbol === name
      name.name
    elsif (string = ::String.try_convert(name))
      ::String.new(string)
    else
      name
    end
  end

  # Validates the constant +name+ looked up in +namespace+ before loading it.
  #
  # Ruby finds each segment of a path like +IRB::VERSION+ through ancestors and, for modules,
  # +Object+, so the path may not live under +namespace+ at all. The block resolves the parent
  # path (+IRB+) the way Ruby does, and the last segment is also validated under the parent's
  # own name.
  def validate_lookup(namespace, name)
    if ::String === name && name.valid_encoding? && name.encoding.ascii_compatible?
      validate qualified_name(namespace, name)

      parent, _, last = name.rpartition("::")
      if !parent.empty? && (owner = constant_name(resolve { yield(parent) }))
        validate "#{owner}::#{last}"
      end
    end
  end

  # Validates the name of the constant that was loaded, which can differ from the name used to
  # look it up (e.g. constants inherited or found in +Object+).
  def validate_loaded(constant)
    validate constant_name(constant)
  end

  # Raises Console1984::Errors::ForbiddenCommandAttempted if +name+ is forbidden.
  def validate(name)
    Console1984.command_executor.validate_command("class #{name}; end") if ::String === name
  rescue Console1984::Errors::SuspiciousCommandAttempted, EncodingError
    # Suspicious terms in a constant name don't prevent loading it, and Ruby can't load a name
    # with an invalid encoding.
  end

  private
    def resolve
      yield
    rescue NameError, TypeError => error
      # A missing constant, or a path through something that isn't a module: loading the full
      # name will raise Ruby's own error.
      raise if error.is_a?(::NoMethodError)
    end

    def constant_name(constant)
      ::Module.instance_method(:name).bind_call(constant) if ::Module === constant
    end

    def qualified_name(namespace, name)
      namespace_name = constant_name(namespace)

      if namespace.equal?(::Object) || namespace_name.nil? || name.start_with?("::")
        name
      else
        "#{namespace_name}::#{name}"
      end
    end
end
