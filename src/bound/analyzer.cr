module Bound
  module SourceAnalysis
    module Analyzer
      extend self

      def analyze(root : String, architecture : Architecture)
        case architecture.implementation.language.downcase
        when "crystal" then validate_source(root, architecture, ".cr")
        when "python"  then validate_source(root, architecture, ".py")
        when "ruby"    then validate_source(root, architecture, ".rb")
        when "go"      then validate_source(root, architecture, ".go")
        else                raise Error.new("no compiler backend registered for implementation language #{architecture.implementation.language.inspect}", "BND400", "analyze", root)
        end
      end

      def validate_source(root : String, architecture : Architecture, extension : String)
        root = File.expand_path(root)
        mappings = {} of String => FileMapping
        architecture.files.each do |mapping|
          raise Error.new("file #{mapping.path} has no architecture node", "BND400", "analyze", root) if mapping.node.empty? && !mapping.root_entrypoint
          raise Error.new("file #{mapping.path} is mapped more than once", "BND400", "analyze", root) if mappings.has_key?(mapping.path)
          unless mapping.root_entrypoint || architecture.modules.has_key?(mapping.node)
            raise Error.new("file #{mapping.path} maps to non-module #{mapping.node}", "BND400", "analyze", root)
          end
          absolute = File.join(root, mapping.path)
          raise Error.new("mapped source file #{mapping.path} does not exist", "BND400", "analyze", absolute) unless File.file?(absolute)
          raise Error.new("mapped file #{mapping.path} must be a #{extension} source file", "BND400", "analyze", absolute) unless File.extname(absolute) == extension
          enforce_quality(absolute, File.read(absolute), architecture)
          mappings[mapping.path] = mapping
        end
        architecture.files.each do |mapping|
          next if mapping.node.empty?
          mod = architecture.modules[mapping.node]?
          next unless mod && !mapping.explicit
          location = File.join(root, architecture.module_path(mod.not_nil!))
          absolute = File.join(root, mapping.path)
          unless absolute.starts_with?(location)
            raise Error.new("mapped file #{mapping.path} is outside module #{mapping.node} folder", "BND400", "analyze", absolute)
          end
        end
        scan_unmapped(root, mappings, architecture, extension)
      end

      private def scan_unmapped(root : String, mappings : Hash(String, FileMapping), architecture : Architecture, extension : String)
        Dir.glob(File.join(root, "**", "*#{extension}")).each do |absolute|
          next if absolute.includes?("/.git/") || absolute.includes?("/node_modules/") || absolute.includes?("/__pycache__/") || absolute.includes?("/.venv/")
          relative = Path[absolute].relative_to(Path[root]).to_s
          next if mappings.has_key?(relative)
          architecture.modules.each_value do |mod|
            location = File.join(root, architecture.module_path(mod))
            if absolute.starts_with?(location + "/")
              raise Error.new("#{extension} source file #{relative} has no architecture mapping", "BND400", "analyze", absolute)
            end
          end
        end
      end

      private def enforce_quality(path : String, source : String, architecture : Architecture)
        policy = architecture.quality
        lines = source.lines
        if policy.max_file_lines > 0 && lines.size > policy.max_file_lines
          raise Error.new("file has #{lines.size} lines (maximum #{policy.max_file_lines})", "BND410", "analyze", path)
        end

        declarations = Set(String).new
        lines.each do |line|
          next unless line.starts_with?(line.lstrip)
          if match = /^\s*(class|module|struct|enum|interface|def|func|function|(?:async\s+)?def)\b/.match(line)
            declarations.add(match[1].includes?("def") || ["func", "function"].includes?(match[1]) ? "function" : "type")
          elsif /^\s*[A-Z][A-Za-z0-9_]*\s*=/.match(line)
            declarations.add("constant")
          end
        end
        if policy.rules.one_declaration_kind_per_file && declarations.size > 1
          raise Error.new("file mixes top-level declaration kinds: #{declarations.to_a.sort.join(", ")}", "BND411", "analyze", path)
        end

        lines.each_with_index do |line, index|
          next unless function = /\b(?:def|func|function)\s+[A-Za-z_][A-Za-z0-9_!?]*(?:\s*\([^)]*\))?/.match(line)
          signature = function[0]
          if policy.max_parameters > 0 && signature.includes?("(")
            parameters = signature[/\((.*)\)/, 1].to_s.strip
            count = parameters.empty? ? 0 : parameters.split(",").size
            if count > policy.max_parameters
              raise Error.new("function has #{count} parameters (maximum #{policy.max_parameters})", "BND412", "analyze", path, index + 1, 1)
            end
          end
          next if policy.max_function_lines <= 0 && policy.max_cyclomatic_complexity <= 0
          finish = function_end(lines, index)
          length = finish - index + 1
          if policy.max_function_lines > 0 && length > policy.max_function_lines
            raise Error.new("function exceeds #{policy.max_function_lines} lines (#{length})", "BND413", "analyze", path, index + 1, 1)
          end
          if policy.max_cyclomatic_complexity > 0
            complexity = 1 + lines[index..finish].count { |body_line| !!/\b(if|unless|case|when|for|while|rescue)\b|&&|\|\|/.match(body_line) }
            if complexity > policy.max_cyclomatic_complexity
              raise Error.new("function complexity is #{complexity} (maximum #{policy.max_cyclomatic_complexity})", "BND414", "analyze", path, index + 1, 1)
            end
          end
        end
        if policy.max_nesting_depth > 0
          nesting = [] of Int32
          lines.each_with_index do |line, index|
            stripped = line.strip
            next if stripped.empty? || stripped.starts_with?("#")
            if stripped == "end" || stripped.starts_with?("end ")
              nesting.pop unless nesting.empty?
              next
            end
            if opens_block?(stripped)
              nesting << line.size - line.lstrip.size
              if nesting.size > policy.max_nesting_depth
                raise Error.new("nesting depth is #{nesting.size} (maximum #{policy.max_nesting_depth})", "BND415", "analyze", path, index + 1, 1)
              end
            end
          end
        end
      end

      private def opens_block?(line : String) : Bool
        !!/\b(if|unless|case|for|while|until|begin)\b/.match(line) || line.ends_with?(" do") || line.includes?(" do |")
      end

      private def function_end(lines : Array(String), start : Int32) : Int32
        lines[start..].each_with_index do |line, offset|
          return start + offset if offset > 0 && line.strip == "end"
        end
        lines.size - 1
      end
    end
  end

  alias Analyzer = SourceAnalysis::Analyzer
end
