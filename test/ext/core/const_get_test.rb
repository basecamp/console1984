require "test_helper"

class ConstGetTest < ActiveSupport::TestCase
  setup do
    @console = SupervisedTestConsole.new(user: "jorge", reason: "Some very good reason")
  end

  teardown do
    @console.stop
  end

  test "symbol paths raise as in Ruby" do
    assert_same_error_as_ruby 'Object.const_get(:"File::SEPARATOR")'
  end

  test "paths through a non-module raise as in Ruby" do
    assert_same_error_as_ruby 'Object.const_get("RUBY_VERSION::A::B")'
  end

  test "names in encodings that aren't ASCII compatible raise as in Ruby" do
    assert_same_error_as_ruby 'Object.const_get("String".encode("UTF-16LE"))'
    assert_same_error_as_ruby 'Math.const_get("PI".encode("UTF-16LE"))'
    # Ruby can't render this NameError's message, so compare the error class alone
    assert_same_error_as_ruby 'Object.const_get("String".encode("UTF-16LE").to_sym)', compare_message: false
  end

  test "const_missing runs once per missing constant" do
    namespace = Module.new do
      class << self
        attr_accessor :missing_calls
      end
      self.missing_calls = []

      def self.const_missing(name)
        missing_calls << name
        super
      end
    end
    Object.const_set(:ConstGetTestNamespace, namespace)

    assert_raises(NameError) { @console.execute 'ConstGetTestNamespace.const_get("Missing::Child")' }
    assert_equal [ :Missing ], namespace.missing_calls
  ensure
    Object.send(:remove_const, :ConstGetTestNamespace) if Object.const_defined?(:ConstGetTestNamespace, false)
  end

  private
    def assert_same_error_as_ruby(command, compare_message: true)
      expected = assert_raises(StandardError) { eval(command) }
      actual = assert_raises(StandardError) { @console.execute command }

      assert_equal expected.class, actual.class
      assert_equal expected.message, actual.message if compare_message
    end
end
