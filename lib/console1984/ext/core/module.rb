# Extends +Module+ to prevent invoking class_eval in user commands, and to prevent loading
# forbidden constants dynamically.
#
# We don't use the built-in configurable system from protections.yml for class_eval because
# we use class_eval ourselves to implement it!
module Console1984::Ext::Core::Module
  extend ActiveSupport::Concern

  def instance_eval(*)
    if Console1984.command_executor.from_irb?(caller)
      raise Console1984::Errors::ForbiddenCommandAttempted
    else
      super
    end
  end

  # There are constants we don't want users to reference during a console session. We prevent
  # direct references when validating commands, but users could still load them dynamically:
  #
  #    MyConstant = Object.const_get(("Con" + "sole1984"))
  #    ActiveRecord.const_get(:Encryption)
  #
  # This is defined on +Module+ so that it covers every receiver: classes and modules alike.
  def const_get(*arguments)
    if Console1984.command_executor.executing_user_command? && Console1984.command_executor.from_irb?(caller(1, 1))
      validate_dynamic_constant_reopening(arguments.first)
      super.tap { |constant| validate_dynamic_constant_reference(arguments.first, constant) }
    else
      super
    end
  end

  def method_added(method)
    if Console1984.command_executor.from_irb?(caller) && banned_for_reopening?
      raise Console1984::Errors::ForbiddenCommandExecuted, "Trying to add method `#{method}` to #{self.name}"
    end
  end

  private
    # To validate if it's an invalid constant, we try to declare a class with it. We leverage
    # Console1984::CommandValidator::ForbiddenReopeningValidation here: we don't let users reference
    # constants referring modules or classes we don't allow to extend.
    #
    # See the list +forbidden_reopening+ in +config/protections.yml+.
    def validate_dynamic_constant_reopening(name)
      validating_dynamic_constant { "class #{name}; end" }
    end

    # Validates the full name of the resolved constant against
    # Console1984::CommandValidator::ForbiddenConstantReferenceValidation, so that
    # +ActiveRecord.const_get(:Encryption)+ is checked as +ActiveRecord::Encryption+.
    #
    # See the list +forbidden_constant_reference+ in +config/protections.yml+.
    def validate_dynamic_constant_reference(name, constant)
      validating_dynamic_constant do
        names = [ qualified_constant_name(name) ]
        names << ::Module.instance_method(:name).bind_call(constant) if ::Module === constant
        names.compact.join("\n")
      end
    end

    def qualified_constant_name(name)
      namespace = ::Module.instance_method(:name).bind_call(self)
      name = name.to_s

      if equal?(::Object) || namespace.nil? || name.start_with?("::")
        name
      else
        "#{namespace}::#{name}"
      end
    end

    def validating_dynamic_constant
      Console1984.command_executor.validate_command(yield)
    rescue Console1984::Errors::ForbiddenCommandAttempted
      raise
    rescue StandardError
      # Other errors, like suspicious terms or names that don't parse, don't prevent loading the constant
    end

    def banned_for_reopening?
      classes_and_modules_banned_for_reopening.find do |banned_class_or_module_name|
        "#{self.name}::".start_with?("#{banned_class_or_module_name}::")
      end
    end

    def classes_and_modules_banned_for_reopening
      @classes_and_modules_banned_for_reopening ||= Console1984.protections_config.validations[:forbidden_reopening]
    end
end
