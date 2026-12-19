[1, 2].map { |x| x + 1 }
[1, 2].map { _1 + 1 }
Object.const_get(:Person).first
ActiveSupport.const_get(:Inflector)
"Person".safe_constantize
JSON.const_get(:Parser)
Psych.const_get(:Parser)
"\xff".b.safe_constantize
JSON.const_get(:Parser, false)
JSON.const_get("Parser")
JSON.const_get("::Person").first
