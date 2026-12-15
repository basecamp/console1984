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
  def validate_lookup(namespace, name)
    validate qualified_name(namespace, name)
  end

  # Validates the name of the constant that was loaded, which can differ from the name used to
  # look it up (e.g. constants inherited or found in +Object+).
  def validate_loaded(constant)
    validate ::Module.instance_method(:name).bind_call(constant) if ::Module === constant
  end

  # Raises Console1984::Errors::ForbiddenCommandAttempted if +name+ is forbidden.
  def validate(name)
    Console1984.command_executor.validate_command("class #{name}; end") if ::String === name
  rescue Console1984::Errors::SuspiciousCommandAttempted
    # Suspicious terms in a constant name don't prevent loading it.
  end

  private
    def qualified_name(namespace, name)
      namespace_name = ::Module.instance_method(:name).bind_call(namespace)
      name = name.to_s

      if namespace.equal?(::Object) || namespace_name.nil? || name.start_with?("::")
        name
      else
        "#{namespace_name}::#{name}"
      end
    end
end
