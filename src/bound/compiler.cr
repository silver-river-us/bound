module Bound
  module Compilation
    class Program
      getter path : String
      getter source_root : String
      getter architecture : Architecture

      def initialize(@path, @source_root, @architecture); end

      def to_json(json : JSON::Builder)
        json.object do
          json.field "schema_version", 1
          json.field "program" do
            json.object do
              json.field "path", @path
              json.field "source_root", @source_root
              json.field "architecture" do
                @architecture.to_json(json)
              end
            end
          end
        end
      end
    end

    record Options, skip_implementation : Bool = false, source_root : String? = nil

    def self.compile(path : String, options = Options.new) : Program
      absolute = File.expand_path(path)
      architecture = Bound::Specification::Parser.parse_file(absolute)
      architecture.validate!
      root = options.source_root || File.join(File.dirname(absolute), architecture.implementation.locator)
      root = File.expand_path(root)
      program = Program.new(absolute, root, architecture)
      Bound::SourceAnalysis::Analyzer.analyze(root, architecture) unless options.skip_implementation
      program
    rescue ex : Error
      raise ex
    rescue ex
      phase = ex.message.to_s.includes?("parse") ? "parse" : "resolve"
      code = phase == "parse" ? "BND200" : "BND100"
      raise Error.new(ex.message || ex.class.name, code, phase, path)
    end
  end

  alias Program = Compilation::Program
  alias Options = Compilation::Options

  def self.compile(path : String, options = Options.new) : Program
    Compilation.compile(path, options)
  end
end
