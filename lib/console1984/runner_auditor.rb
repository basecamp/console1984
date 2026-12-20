class Console1984::RunnerAuditor < Console1984::CommandAuditor
  def audit(arguments)
    # Rails replaces ARGV with just the script arguments after the runner hook.
    record "rails runner", arguments.size == 1 ? arguments.first : arguments.inspect
  ensure
    Console1984.session_logger.finish_session
  end
end
