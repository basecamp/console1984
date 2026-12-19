name = Object.new

def name.to_s
  "Person"
end

def name.to_str
  "I" + "RB::VERSION"
end

Object.const_get(name)
