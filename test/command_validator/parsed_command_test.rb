require "test_helper"

class ParsedCommandTest < ActiveSupport::TestCase
  test "parse constants" do
    assert_constants ["Topic"], <<~RB
      Topic.last.name
    RB

    assert_constants ["Incineratable", "Topic", "ActiveRecord::Base::Whatever"], <<~RB
      include Incineratable
      Topic.last
      ActiveRecord::Base::Whatever.connection = :whatever
    RB

    assert_constants ["Bar", "Foo"], <<~RB
      def method(foo = Bar)
        foo = Foo.from_config
      end
    RB

    assert_constants ["SomeClass"], <<~RB
      ::SomeClass.hi
    RB
  end

  test "parse declarations" do
    assert_declaration ["Topic", "Book", "People", "Some::Base::Class", "MyClass", "MyModule"], <<~RB
      class Topic
      end

      class Book < ActiveRecord::Base
      end

      module People
      end

      class Some::Base::Class
      end

      module MyModule
        class MyClass
        end
      end
    RB
  end

  test "parse declaration that starts with identifier" do
    assert_declaration [], <<~RB
      t = Topic
      class t::Subtopic
      end
    RB
  end

  test "parse constant assignments" do
    assert_constant_assignment ["Topic"], <<~RB
      MyTopic = Topic
    RB

    assert_constant_assignment ["Topic"], <<~RB
      MyTopic = MyOtherTopic = Topic
    RB
  end

  test "parse constant paths without warnings" do
    assert_silent do
      parsed_command = Console1984::CommandValidator::ParsedCommand.new <<~RB
        Foo::Bar::Baz.call
      RB

      assert_equal ["Foo::Bar::Baz"], parsed_command.constants
    end
  end

  if RUBY_VERSION >= "4.0"
    test "parse constants from Ruby 4.0 syntax" do
      # Logical operators at line beginning is new syntax in Ruby 4.0
      assert_constants ["Foo", "Bar"], <<~RB
        result = Foo
          || Bar
      RB
    end
  end

  test "parse constants in blocks with block, numbered and it parameters" do
    assert_constants ["Foo", "Bar"], "Foo.each { |x| Bar }"
    assert_constants ["Foo", "Bar"], "Foo.each { _1; Bar }"
    assert_constants ["Foo", "Bar"], "Foo.each { it; Bar }"
  end

  test "parse constants in nodes without a dedicated handler" do
    const = Parser::AST::Node.new(:const, [ nil, :Foo ])
    ast = Parser::AST::Node.new(:some_future_node, [ :whatever, Parser::AST::Node.new(:begin, [ const ]) ])

    parser = Console1984::CommandValidator::CommandParser.new
    parser.process(ast)

    assert_equal ["Foo"], parser.constants
  end

  test "syntax errors are handled gracefully" do
    parsed_command = Console1984::CommandValidator::ParsedCommand.new <<~RB
      def 12'39u````
    RB

    assert_equal [], parsed_command.constants
    assert_equal [], parsed_command.declared_classes_or_modules
  end

  private
    def assert_constants(expected_constants, source)
      parsed_command = Console1984::CommandValidator::ParsedCommand.new(source)
      assert_equal expected_constants, parsed_command.constants
    end

    def assert_declaration(expected_constants, source)
      parsed_command = Console1984::CommandValidator::ParsedCommand.new(source)
      assert_equal expected_constants, parsed_command.declared_classes_or_modules
    end

    def assert_constant_assignment(expected_constants, source)
      parsed_command = Console1984::CommandValidator::ParsedCommand.new(source)
      assert_equal expected_constants, parsed_command.constant_assignments
    end
end
