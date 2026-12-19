require "test_helper"

class TamperingProtectionTest < ActiveSupport::TestCase
  setup do
    @console = SupervisedTestConsole.new(user: "jorge", reason: "Some very good reason")
  end

  teardown do
    @console.stop
  end

  CASES_PATH = Console1984::Engine.root.join("test", "tampering_cases")

  Dir.glob(File.join(CASES_PATH, "flagged", "**/*.rb")) do |file_path|
    relative_path = Pathname.new(file_path).relative_path_from CASES_PATH
    test "detected tampering case #{relative_path}" do
      source = File.read(file_path)

      assert_forbidden_command_attempted source
    end
  end

  Dir.glob(File.join(CASES_PATH, "allowed", "**/*.rb")) do |file_path|
    relative_path = Pathname.new(file_path).relative_path_from CASES_PATH
    test "allowed example #{relative_path}" do
      source = File.read(file_path)
      assert_command_allowed source
    end
  end

  test "entering suspicious keywords will execute the command but will flag the session as sensitive" do
    command = "puts 'console_1984 rules'"

    assert_audit_trail commands: [command] do
      assert_difference -> { Console1984::SensitiveAccess.count }, +1 do
        @console.execute command
      end

      assert @console.output.include?("console_1984 rules")
    end
  end

  test "let users create classes on the fly and open existing classes" do
    assert_no_difference -> { Console1984::SensitiveAccess.count } do
      @console.execute <<~RB
        class Integer
          def my_test_console1984_method
          end
        end

        class SomeConsoleTestClass
        end
      RB
    end
  end

  test "encrypted data can't be decrypted in protected mode by referencing encryption classes in blocks or dynamically" do
    person = people(:julia)

    [
      "Person.find(#{person.id}).then { ActiveRecord::Encryption::Encryptor.new.decrypt(it.ciphertext_for(:name)) }",
      "Person.find(#{person.id}).then { ActiveRecord::Encryption::Encryptor.new.decrypt(_1.ciphertext_for(:name)) }",
      "ActiveRecord.const_get(:Encryption)::Encryptor.new.decrypt(Person.find(#{person.id}).ciphertext_for(:name))"
    ].each do |command|
      assert_nil @console.execute(command), command
      assert_kind_of Console1984::Errors::ForbiddenCommandAttempted, Console1984.command_executor.last_suspicious_command_error, command
    end
  end

  test "reopening a forbidden class will exit from IRB" do
    @console.execute <<~RB
      def my_constant
        ActiveRecord
      end

      class my_constant::Base
        # This will execute, so we don't want to override a real method that could affect other tests.
        def fake_save!(*args)
          puts "ActiveRecord::Base#save! overridden!"
        end
      end
    RB

    assert IRB.CurrentContext.exited?
  end

  private
    def assert_forbidden_command_attempted(command)
      assert_audit_trail commands: [command] do
        assert_difference -> { Console1984::SensitiveAccess.count }, +1 do
          @console.execute command
          puts @console.output
        end
      end

      assert_includes @console.output, "Forbidden command attempted"
      assert Console1984::Command.last.sensitive?
    end

    def assert_command_allowed(command)
      assert_no_difference -> { Console1984::SensitiveAccess.count } do
        @console.execute command
        puts @console.output
      end

      puts @console.output
      assert_not_includes @console.output, "Forbidden command attempted"
      assert_not Console1984::Command.last.sensitive?
    end
end
