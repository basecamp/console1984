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
  # See Console1984::Ext::Core::DynamicConstants.
  def const_get(*arguments)
    if arguments.any? && Console1984.command_executor.executing_user_command? && Console1984.command_executor.from_irb?(caller(1, 1))
      name, *rest = arguments
      plain_name = Console1984::Ext::Core::DynamicConstants.plain_name(name)

      Console1984::Ext::Core::DynamicConstants.validate_lookup(self, plain_name) do |parent|
        # Only resolve a parent that exists, so a user's +const_missing+ doesn't run twice.
        super(parent, *rest) if ::Module.instance_method(:const_defined?).bind_call(self, parent, *rest)
      end

      # Pass on a converted name, so Ruby loads the name we validated, but keep symbols, which
      # Ruby treats differently (it doesn't resolve paths in them).
      loaded_name = ::Symbol === name ? name : plain_name
      super(loaded_name, *rest).tap { |constant| Console1984::Ext::Core::DynamicConstants.validate_loaded(constant) }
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
    def banned_for_reopening?
      classes_and_modules_banned_for_reopening.find do |banned_class_or_module_name|
        "#{self.name}::".start_with?("#{banned_class_or_module_name}::")
      end
    end

    def classes_and_modules_banned_for_reopening
      @classes_and_modules_banned_for_reopening ||= Console1984.protections_config.validations[:forbidden_reopening]
    end
end
