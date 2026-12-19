class Console1984::QueryAuditor < Console1984::CommandAuditor
  def self.install
    ActiveSupport::Notifications.subscribe("query.rails", new)
  end

  def start(name, id, payload)
    return unless Console1984.running_protected_environment?

    record "rails query", payload[:expression].to_s
  end

  def finish(name, id, payload)
    return unless Console1984.running_protected_environment?

    Console1984.session_logger.finish_session
  end
end
