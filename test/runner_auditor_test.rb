require "test_helper"
require "rails/command"
require "tempfile"

class RunnerAuditorTest < ActiveSupport::TestCase
  setup do
    @reason = ENV["CONSOLE_REASON"]
    @agent = ENV["CLAUDECODE"]
    @username = Console1984.username_resolver.username
    @audit_runner = Console1984.config.audit_runner
  end

  teardown do
    ENV["CONSOLE_REASON"] = @reason
    ENV["CLAUDECODE"] = @agent
    Console1984.username_resolver.username = @username
    Console1984.config.audit_runner = @audit_runner
  end

  test "runner auditing is opt-in" do
    assert_no_difference -> { Console1984::Session.count } do
      Rails::Command.invoke("runner", [ "1 + 1" ])
    end
  end

  test "skips unprotected environments even when enabled" do
    Console1984.config.audit_runner = true
    Console1984.config.stubs(:protected_environments).returns([])

    assert_no_difference -> { Console1984::Session.count } do
      Rails::Command.invoke("runner", [ "1 + 1" ])
    end
  end

  test "does not swallow recording failures or leave a current session" do
    Console1984.config.audit_runner = true
    Console1984.session_logger.expects(:before_executing).raises(ActiveRecord::RecordNotSaved)

    Dir.mktmpdir do |dir|
      marker = File.join(dir, "ran")
      assert_raises(ActiveRecord::RecordNotSaved) do
        Rails::Command.invoke("runner", [ "File.write(ARGV.first, 'ran')", marker ])
      end
      assert_not File.exist?(marker)
    end
    assert_nil Console1984.session_logger.current_session
  end

  test "records inline code before it runs" do
    Console1984.config.audit_runner = true
    Console1984.username_resolver.username = "jorge"
    ENV["CLAUDECODE"] = "1"
    ENV["CONSOLE_REASON"] = "Check\nqueue"

    code = "puts Console1984::Command.last.statements"

    assert_output("#{code}\n") do
      Rails::Command.invoke("runner", [ code ])
    end

    session = Console1984::Session.last
    assert_equal "jorge", session.user.username
    assert_equal "rails runner (via Claude Code): Check queue", session.reason
    assert_equal code, session.commands.first.statements
    assert_nil Console1984.session_logger.current_session
  end

  test "records the file path and passes only the script arguments to the file" do
    Console1984.config.audit_runner = true
    original_name = $0
    arguments = [ "two words", "a\nb" ]

    Tempfile.create([ "script", ".rb" ]) do |file|
      file.write("puts ARGV.inspect")
      file.flush

      assert_output("#{arguments.inspect}\n") do
        Rails::Command.invoke("runner", [ file.path, *arguments ])
      end
      assert_equal [ file.path, *arguments ].inspect, Console1984::Command.last.statements
    end
  ensure
    $0 = original_name
  end

  test "records the stdin marker without consuming the stream" do
    Console1984.config.audit_runner = true
    original_stdin = $stdin
    $stdin = StringIO.new("puts 42")

    assert_output("42\n") do
      Rails::Command.invoke("runner", [ "-" ])
    end
    assert_equal "-", Console1984::Command.last.statements
  ensure
    $stdin = original_stdin
  end
end
