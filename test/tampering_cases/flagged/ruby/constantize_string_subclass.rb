class ConsoleTestString < String
  def present?
    false
  end
end

ConsoleTestString.new("I" + "RB").constantize
