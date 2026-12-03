module Bound
  def self.compile(path : String) : Architecture
    Parser.parse_file(path).validate!
  end
end
