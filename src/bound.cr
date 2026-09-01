require "json"
require "file_utils"
require "option_parser"
require "process"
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

    def to_json(json : JSON::Builder)
      json.object do
        json.field "code", @code
        json.field "phase", @phase
        json.field "path", @path
        json.field "line", @line if @line > 0
        json.field "column", @column if @column > 0
        json.field "severity", "error"
        json.field "message", @message
        json.field "suggestion", @suggestion unless @suggestion.nil?
      end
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

  class QualityRules
    property one_declaration_kind_per_file : Bool

    def initialize(@one_declaration_kind_per_file = false); end
  end

  class QualityPolicy
    property max_function_lines : Int32
    property max_cyclomatic_complexity : Int32
    property max_nesting_depth : Int32
    property max_parameters : Int32
    property max_file_lines : Int32
    property rules : QualityRules

    def initialize(@max_function_lines = 0, @max_cyclomatic_complexity = 0, @max_nesting_depth = 0, @max_parameters = 0, @max_file_lines = 0, @rules = QualityRules.new); end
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
    property quality : QualityPolicy
    getter span : Span

    def initialize(@name = "", @description = "", @implementation = Implementation.new, @contexts = {} of String => Context, @objects = {} of String => ObjectType, @modules = {} of String => ModuleNode, @relations = [] of Relation, @files = [] of FileMapping, @imports = [] of ImportDecl, @quality = QualityPolicy.new, @span = Span.new); end

    def validate!
      raise Error.new("architecture name is required", "BND300", "validate") if @name.empty?
      raise Error.new("architecture must declare an implementation", "BND300", "validate") if @implementation.language.empty? || @implementation.locator.empty?
      materialize_module_files!
      @modules.each do |name, mod|
        raise Error.new("architecture has an invalid module", "BND300", "validate") if mod.qualified != name || mod.name.empty? || mod.context.empty?
        context = @contexts[mod.context]?
        raise Error.new("module #{name} references unknown context #{mod.context}", "BND300", "validate") unless context
        if !mod.implements.empty? && !context.not_nil!.interfaces.has_key?(mod.implements)
          raise Error.new("module #{name} implements unknown interface #{mod.implements}", "BND300", "validate")
        end
        mod.uses.each { |dependency| raise Error.new("module #{name} uses unknown interface or module #{dependency}", "BND300", "validate") unless valid_module_dependency?(mod, dependency) }
      end
      seen = Set(String).new
      @files.each do |mapping|
        clean = FileMapping.clean_path(mapping.path)
        raise Error.new("file mapping #{mapping.path.inspect} must be a relative path", "BND300", "validate") if mapping.path.empty? || clean == "." || Path[mapping.path].absolute? || clean == ".." || clean.starts_with?("../")
        raise Error.new("file mapping #{mapping.path.inspect} must use a normalized relative path", "BND300", "validate") if mapping.path != clean
        raise Error.new("file #{mapping.path} is mapped more than once", "BND300", "validate") if seen.includes?(mapping.path)
        if !mapping.root_entrypoint && !@modules.has_key?(mapping.node)
          raise Error.new("file #{mapping.path} must map to a private module, got #{mapping.node}", "BND300", "validate")
        end
        seen.add(mapping.path)
      end
      @objects.each do |name, object|
        raise Error.new("architecture has an invalid domain type", "BND300", "validate") unless object.name == name && ["entity", "value"].includes?(object.kind)
        object.attributes.each do |attribute_name, attribute|
          raise Error.new("architecture domain type #{name} has an invalid state", "BND300", "validate") if attribute.name != attribute_name || attribute.type.empty?
          raise Error.new("architecture domain type #{name} references unknown type #{attribute.type}", "BND300", "validate") unless valid_architecture_type?(attribute.type)
        end
        raise Error.new("value #{name} cannot declare behavior", "BND300", "validate") if object.kind == "value" && !object.operations.empty?
        validate_operations!("domain type #{name}", object.operations) { |type| valid_architecture_type?(type) }
      end
      @contexts.each_value do |context|
        context.interfaces.each do |interface_name, contract|
          raise Error.new("context #{context.name} has an invalid interface", "BND300", "validate") unless interface_name == contract.name
          contract.types.each do |type_name, object|
            raise Error.new("interface #{context.name}.#{interface_name} has an invalid type", "BND300", "validate") unless object.name == type_name && ["entity", "value"].includes?(object.kind)
            object.attributes.each do |attribute_name, attribute|
              raise Error.new("interface #{context.name}.#{interface_name} has an invalid state", "BND300", "validate") if attribute.name != attribute_name || attribute.type.empty?
              raise Error.new("interface #{context.name}.#{interface_name} type #{type_name} references unknown type #{attribute.type}", "BND300", "validate") unless valid_contract_type?(context.name, contract, attribute.type)
            end
            raise Error.new("value #{type_name} cannot declare behavior", "BND300", "validate") if object.kind == "value" && !object.operations.empty?
            validate_operations!("interface #{context.name}.#{interface_name} type #{type_name}", object.operations) { |type| valid_contract_type?(context.name, contract, type) }
          end
          validate_operations!("interface #{context.name}.#{interface_name}", contract.operations) { |type| valid_contract_type?(context.name, contract, type) }
        end
        context.exposes.each { |exposed| raise Error.new("context #{context.name} exposes undefined interface #{exposed}", "BND300", "validate") unless context.interfaces.has_key?(exposed) }
      end
      relation_keys = Set(String).new
      @relations.each do |relation|
        key = [relation.from, relation.to, relation.via].join("\0")
        raise Error.new("duplicate relationship from #{relation.from} to #{relation.to}", "BND300", "validate") if relation_keys.includes?(key)
        raise Error.new("relationship references unknown context #{relation.from}", "BND300", "validate") unless @contexts.has_key?(relation.from)
        raise Error.new("relationship references unknown context #{relation.to}", "BND300", "validate") unless @contexts.has_key?(relation.to)
        raise Error.new("context #{relation.from} cannot depend on itself", "BND300", "validate") if relation.from == relation.to
        if !relation.via.empty?
          target = @contexts[relation.to]
          raise Error.new("#{relation.to} does not expose #{relation.via}", "BND300", "validate") unless target.not_nil!.exposes.includes?(relation.via)
          raise Error.new("#{relation.to} exposes undefined interface #{relation.via}", "BND300", "validate") unless target.not_nil!.interfaces.has_key?(relation.via)
        end
        relation_keys.add(key)
      end
      validate_context_quality!
      self
    end

    def materialize_module_files!
      @implementation.language = Specification::Languages.normalize(@implementation.language)
      extension = Specification::Languages.extension_for(@implementation.language)
      raise Error.new("unsupported implementation language #{@implementation.language}", "BND300", "validate") unless extension
      @files.each { |file| file.path = "#{file.entrypoint_name}#{extension}" if file.root_entrypoint }
      mapped = Set(String).new(@files.select(&.entrypoint).map { |file| "#{file.node}.#{file.entrypoint_name}" })
      @modules.each_value do |mod|
        duplicate_files = Set(String).new
        mod.files.each do |name|
          raise Error.new("module #{mod.qualified} declares file #{name} more than once", "BND300", "validate") if duplicate_files.includes?(name)
          duplicate_files.add(name)
          @files << FileMapping.new(File.join(module_file_path(mod), "#{name}#{extension}"), mod.qualified)
        end
        mod.entrypoints.each do |entrypoint|
          key = "#{mod.qualified}.#{entrypoint}"
          next if mapped.includes?(key)
          @files << FileMapping.new(File.join(module_entrypoint_path(mod, entrypoint), "main#{extension}"), mod.qualified, true, entrypoint)
          mapped.add(key)
        end
        mod.files.clear
      end
    end

    def module_path(mod : ModuleNode) : String
      parts = [] of String
      current : ModuleNode? = mod
      while current
        parts << Conventional.folder(current.not_nil!.name)
        current = current.not_nil!.parent.empty? ? nil : @modules[current.not_nil!.parent]?
      end
      parts.reverse.join("/")
    end

    def module_file_path(mod : ModuleNode) : String
      module_path(mod)
    end

    def module_entrypoint_path(mod : ModuleNode, entrypoint : String) : String
      return module_path(mod) if Conventional.folder(mod.name) == "command" || Conventional.entrypoint(mod.name) == Conventional.entrypoint(entrypoint)
      File.join(module_path(mod), "command", Conventional.entrypoint(entrypoint))
    end

    private def valid_architecture_type?(type : String) : Bool
      base = type.ends_with?("[]") ? type[0...-2] : type
      ["any", "bool", "decimal", "float", "int", "string", "timestamp"].includes?(base) || @objects.has_key?(base)
    end

    private def base_type(type : String) : String
      type.ends_with?("[]") ? type[0...-2] : type
    end

    private def valid_contract_type?(context_name : String, contract : Interface, type : String) : Bool
      base = type.ends_with?("[]") ? type[0...-2] : type
      return true if ["any", "bool", "decimal", "float", "int", "string", "timestamp"].includes?(base)
      return true if contract.types.has_key?(base) || @objects.has_key?(base)
      parts = base.split(".")
      if parts.size == 2
        local = @contexts[context_name]?
        target = local.try(&.interfaces[parts[0]]?)
        return !target.nil? && target.not_nil!.types.has_key?(parts[1])
      end
      return false unless parts.size == 3
      target_context = @contexts[parts[0]]?
      return false unless target_context && target_context.not_nil!.exposes.includes?(parts[1])
      return false unless @relations.any? { |relation| relation.from == context_name && relation.to == parts[0] && relation.via == parts[1] }
      target_context.not_nil!.interfaces[parts[1]]?.try(&.types.has_key?(parts[2])) || false
    end

    private def validate_operations!(scope : String, operations : Hash(String, Operation), &valid_type : String -> Bool)
      operations.each do |name, operation|
        raise Error.new("#{scope} has an invalid behavior", "BND300", "validate") if name != operation.name || operation.name.empty?
        parameter_names = Set(String).new
        operation.parameters.each do |parameter|
          raise Error.new("#{scope} behavior #{name} has an invalid parameter", "BND300", "validate") if parameter.name.empty? || parameter_names.includes?(parameter.name) || parameter.type.empty?
          parameter_names.add(parameter.name)
          raise Error.new("#{scope} behavior #{name} references unknown type #{parameter.type}", "BND300", "validate") unless valid_type.call(parameter.type)
        end
        unless operation.returns.empty? || valid_type.call(operation.returns)
          raise Error.new("#{scope} behavior #{name} references unknown type #{operation.returns}", "BND300", "validate")
        end
      end
    end

    private def validate_context_quality!
      if @contexts.size > 1
        connected = Set(String).new
        @relations.each { |relation| connected.add(relation.from); connected.add(relation.to) }
        @contexts.each_key { |name| raise Error.new("context #{name} is unreachable", "BND300", "validate") unless connected.includes?(name) }
      end
      @contexts.each do |context_name, context|
        context.interfaces.each_key do |interface_name|
          used = context.exposes.includes?(interface_name)
          @relations.each { |relation| used = true if relation.to == context_name && relation.via == interface_name }
          @modules.each_value do |mod|
            next unless mod.context == context_name
            used = true if mod.implements == interface_name || mod.uses.includes?(interface_name) || mod.uses.includes?("#{context_name}.#{interface_name}")
          end
          context.interfaces.each_value do |contract|
            contract.types.each_value do |object|
              object.attributes.each_value { |attribute| used = true if base_type(attribute.type).starts_with?("#{interface_name}.") }
              object.operations.each_value do |operation|
                used = true if base_type(operation.returns).starts_with?("#{interface_name}.")
                operation.parameters.each { |parameter| used = true if base_type(parameter.type).starts_with?("#{interface_name}.") }
              end
            end
            contract.operations.each_value do |operation|
              used = true if base_type(operation.returns).starts_with?("#{interface_name}.")
              operation.parameters.each { |parameter| used = true if base_type(parameter.type).starts_with?("#{interface_name}.") }
            end
          end
          raise Error.new("interface #{context_name}.#{interface_name} is unused", "BND300", "validate") unless used
        end
      end
      state = {} of String => Int32
      @contexts.each_key { |name| detect_cycle!(name, state) if state[name]?.nil? }
    end

    private def detect_cycle!(name : String, state : Hash(String, Int32))
      state[name] = 1
      @relations.select { |relation| relation.from == name }.each do |relation|
        raise Error.new("suspicious dependency cycle involving contexts #{name} and #{relation.to}", "BND300", "validate") if state[relation.to]? == 1
        detect_cycle!(relation.to, state) if state[relation.to]?.nil?
      end
      state[name] = 2
    end

    private def valid_module_dependency?(mod : ModuleNode, dependency : String) : Bool
      return true if @modules[dependency]?.try { |target| target.context == mod.context }
      return true if @modules.has_key?("#{mod.qualified}.#{dependency}") || (!mod.parent.empty? && @modules.has_key?("#{mod.parent}.#{dependency}"))
      context = @contexts[mod.context]
      return true if context && context.interfaces.has_key?(dependency)
      parts = dependency.split(".")
      return false unless parts.size == 2
      target = @contexts[parts[0]]?
      !target.nil? && target.not_nil!.exposes.includes?(parts[1]) && @relations.any? { |r| r.from == mod.context && r.to == parts[0] }
    end
  end

  # The public facade is organized around why code exists. Technical layers
  # remain implementation details inside each capability namespace.
  module Diagnostics
    alias Error = Bound::Error
    alias Span = Bound::Span
  end

  module Specification
    alias Architecture = Bound::Architecture
    alias Implementation = Bound::Implementation
    alias Attribute = Bound::Attribute
    alias Parameter = Bound::Parameter
    alias Operation = Bound::Operation
    alias ObjectType = Bound::ObjectType
    alias Interface = Bound::Interface
    alias ModuleNode = Bound::ModuleNode
    alias Context = Bound::Context
    alias Relation = Bound::Relation
    alias FileMapping = Bound::FileMapping
    alias ImportDecl = Bound::ImportDecl
    alias QualityRules = Bound::QualityRules
    alias QualityPolicy = Bound::QualityPolicy

    # Target-language metadata belongs to the specification capability. Keep
    # normalization and file extensions in one place so validation and source
    # analysis cannot disagree about whether a language is supported.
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

  # Compatibility aliases keep the original Crystal API stable while new code
  # can depend on the screaming `Bound::Specification` namespace.
  alias Conventional = Specification::Conventions

  module Compilation; end

  module SourceAnalysis; end

  module ArchitectureViews; end

  module Presentation; end

  module Editor; end
end

# Public shard entrypoint: requiring `bound` exposes the complete namespaced
# capability facade. Executable entrypoints compose the presentation/editor
# boundaries separately so the library remains safe to require.
require "./bound/json"
require "./bound/parser"
require "./bound/analyzer"
require "./bound/compiler"
require "./bound/format"
require "./bound/render"
require "./bound/lsp"
