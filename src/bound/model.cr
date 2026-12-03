require "set"

module Bound
  VERSION = "0.1.0"

  class Error < Exception
    getter line : Int32
    getter column : Int32
    getter code : String
    getter phase : String
    getter path : String
    getter suggestion : String?

    def initialize(@message : String, @code = "BND000", @phase = "error", @path = "", @line = 0, @column = 0, @suggestion = nil)
      super(@message)
    end
  end

  class Span
    property line : Int32
    property column : Int32

    def initialize(@line = 0, @column = 0); end
  end

  class Implementation
    property language : String
    property locator : String

    def initialize(@language = "", @locator = ""); end
  end

  class Attribute
    property name : String
    property type : String
    property description : String

    def initialize(@name = "", @type = "", @description = ""); end
  end

  class Parameter
    property name : String
    property type : String

    def initialize(@name = "", @type = ""); end
  end

  class Operation
    property name : String
    property signature : String
    property description : String
    property parameters : Array(Parameter)
    property returns : String

    def initialize(@name = "", @signature = "", @description = "", @parameters = [] of Parameter, @returns = ""); end
  end

  class ObjectType
    property name : String
    property kind : String
    property description : String
    property attributes : Hash(String, Attribute)
    property operations : Hash(String, Operation)
    getter span : Span

    def initialize(@name = "", @kind = "", @description = "", @attributes = {} of String => Attribute, @operations = {} of String => Operation, @span = Span.new); end
  end

  class Interface
    property name : String
    property description : String
    property types : Hash(String, ObjectType)
    property operations : Hash(String, Operation)
    getter span : Span

    def initialize(@name = "", @description = "", @types = {} of String => ObjectType, @operations = {} of String => Operation, @span = Span.new); end
  end

  class ModuleNode
    property name : String
    property qualified : String
    property context : String
    property parent : String
    property implements : String
    property uses : Set(String)
    property files : Array(String)
    property modules : Hash(String, ModuleNode)
    property entrypoints : Set(String)
    getter span : Span

    def initialize(@name = "", @qualified = "", @context = "", @parent = "", @implements = "", @uses = Set(String).new, @files = [] of String, @modules = {} of String => ModuleNode, @entrypoints = Set(String).new, @span = Span.new); end
  end

  class Context
    property name : String
    property description : String
    property imports : Array(ImportDecl)
    property exposes : Set(String)
    property interfaces : Hash(String, Interface)
    property modules : Hash(String, ModuleNode)
    getter span : Span

    def initialize(@name = "", @description = "", @imports = [] of ImportDecl, @exposes = Set(String).new, @interfaces = {} of String => Interface, @modules = {} of String => ModuleNode, @span = Span.new); end
  end

  class Relation
    property from : String
    property to : String
    property via : String
    property description : String
    getter span : Span

    def initialize(@from = "", @to = "", @via = "", @description = "", @span = Span.new); end
  end

  class FileMapping
    property path : String
    property node : String
    property entrypoint : Bool
    property entrypoint_name : String
    property explicit : Bool
    property root_entrypoint : Bool

    def initialize(@path = "", @node = "", @entrypoint = false, @entrypoint_name = "", @explicit = false, @root_entrypoint = false); end

    def self.clean_path(path : String) : String
      Path[path].normalize.to_s
    end
  end

  class ImportDecl
    property symbol : String
    property kind : String
    property path : String

    def initialize(@symbol = "", @kind = "", @path = ""); end
  end

  class Architecture
    property name : String
    property description : String
    property implementation : Implementation
    property contexts : Hash(String, Context)
    property objects : Hash(String, ObjectType)
    property modules : Hash(String, ModuleNode)
    property relations : Array(Relation)
    property files : Array(FileMapping)
    property imports : Array(ImportDecl)
    getter span : Span

    def initialize(@name = "", @description = "", @implementation = Implementation.new, @contexts = {} of String => Context, @objects = {} of String => ObjectType, @modules = {} of String => ModuleNode, @relations = [] of Relation, @files = [] of FileMapping, @imports = [] of ImportDecl, @span = Span.new); end
  end

  module Specification
    module Languages
      EXTENSIONS = {
        "crystal"    => ".cr",
        "go"         => ".go",
        "python"     => ".py",
        "ruby"       => ".rb",
        "rust"       => ".rs",
        "typescript" => ".ts",
      }

      def self.normalize(value : String) : String
        value.strip.downcase
      end

      def self.extension_for(value : String) : String?
        EXTENSIONS[normalize(value)]?
      end
    end

    module Conventions
      extend self

      def folder(value : String) : String
        value.gsub(/([a-z0-9])([A-Z])/, "\\1_\\2").downcase.gsub(/[^a-z0-9_]+/, "_").strip("_")
      end

      def entrypoint(value : String) : String
        folder(value).sub(/^(.*?)(?:_)?(?:command|cli)$/, "\\1")
      end
    end
  end

  alias Conventional = Specification::Conventions
end
