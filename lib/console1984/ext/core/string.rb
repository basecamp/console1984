# Prevents loading forbidden classes dynamically.
#
# See extension to +Console1984::Ext::Core::Module#const_get+.
module Console1984::Ext::Core::String
  extend ActiveSupport::Concern

  include Console1984::Freezeable
  self.prevent_instance_data_manipulation_after_freezing = false

  def constantize
    if Console1984.command_executor.from_irb?(caller)
      Console1984::Ext::Core::DynamicConstants.validate(self)
    end

    super
  end

  def safe_constantize
    if Console1984.command_executor.from_irb?(caller)
      Console1984::Ext::Core::DynamicConstants.validate(self)
    end

    super
  end
end
