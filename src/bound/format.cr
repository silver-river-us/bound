module Bound
  module Specification
    module Formatter
      extend self

      def format(source : String) : String
        output = String::Builder.new
        indent = 0
        document = false
        source.lines.each_with_index do |raw, index|
          line = raw.strip
          if line.empty?
            output << '\n'
            next
          end
          if line == "\"\"\""
            output << ("  " * indent) << line << '\n'
            document = !document
            next
          end
          if document
            output << ("  " * indent) << line << '\n'
            next
          end
          if line == "end"
            raise Error.new("unexpected end", "BND200", "format", "", index + 1, 1) if indent == 0
            indent -= 1
          end
          output << ("  " * indent) << line << '\n'
          indent += 1 if line.ends_with?(" do") || line == "quality" || line == "rules"
        end
        raise Error.new("unterminated documentation block", "BND200", "format") if document
        raise Error.new("unclosed block", "BND200", "format") unless indent == 0
        output.to_s
      end
    end
  end

  alias Formatter = Specification::Formatter
end
