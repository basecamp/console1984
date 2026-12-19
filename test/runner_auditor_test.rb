require "test_helper"

class RunnerAuditorTest < ActiveSupport::TestCase
  setup do
    @arguments = ARGV.dup
    @reason = ENV["CONSOLE_REASON"]
    @agent = ENV["CLAUDECODE"]
    @username = Console1984.username_resolver.username
    @audit_runner = Console1984.config.audit_runner
  end

  teardown do
    ARGV.replace(@arguments)
    ENV["CONSOLE_REASON"] = @reason
    ENV["CLAUDECODE"] = @agent
    Console1984.username_resolver.username = @username
    Console1984.config.audit_runner = @audit_runner
  end

  test "runner auditing is opt-in" do
    ARGV.replace([ "puts 42" ])
    assert_no_difference -> { Console1984::Session.count } do
      Rails.application.load_runner
    end
  end

  test "skips unprotected environments even when enabled" do
    Console1984.config.audit_runner = true
    Console1984.config.stubs(:protected_environments).returns([])
    ARGV.replace([ "puts 42" ])

    assert_no_difference -> { Console1984::Session.count } do
      Rails.application.load_runner
    end
  end

  test "does not swallow recording failures or leave a current session" do
    Console1984.config.audit_runner = true
    Console1984.session_logger.expects(:before_executing).raises(ActiveRecord::RecordNotSaved)

    assert_raises(ActiveRecord::RecordNotSaved) { Rails.application.load_runner }
    assert_nil Console1984.session_logger.current_session
  end

  test "records the invocation before the runner replaces ARGV" do
    Console1984.config.audit_runner = true
    Console1984.username_resolver.username = "jorge"
    ENV["CLAUDECODE"] = "1"
    ENV["CONSOLE_REASON"] = "Check\nqueue"
    ARGV.replace([ "puts 42" ])

    assert_difference -> { Console1984::Session.count }, 1 do
      Rails.application.load_runner
    end

    session = Console1984::Session.last
    assert_equal "jorge", session.user.username
    assert_equal "rails runner (via Claude Code): Check queue", session.reason
    assert_equal "puts 42", session.commands.first.statements
    assert_nil Console1984.session_logger.current_session
  end

  test "keeps script argument boundaries without changing ARGV" do
    Console1984.config.audit_runner = true
    arguments = [ "script.rb", "two words", "a\nb" ]
    ARGV.replace(arguments)

    Rails.application.load_runner

    assert_equal arguments, ARGV
    assert_equal arguments.inspect, Console1984::Command.last.statements
  end
end
