module Bound
  class Implementation
    def to_json(json : JSON::Builder)
      json.object { json.field "language", @language; json.field "locator", @locator }
    end
  end

  class Attribute
    def to_json(json : JSON::Builder)
      json.object { json.field "name", @name; json.field "type", @type; json.field "description", @description unless @description.empty? }
    end
  end

  class Parameter
    def to_json(json : JSON::Builder)
      json.object { json.field "name", @name; json.field "type", @type }
    end
  end

  class Operation
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "signature", @signature
        json.field "description", @description unless @description.empty?
        json.field "parameters", @parameters
        json.field "returns", @returns unless @returns.empty?
      end
    end
  end

  class ObjectType
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "kind", @kind
        json.field "description", @description unless @description.empty?
        json.field "attributes", @attributes; json.field "operations", @operations
      end
    end
  end

  class Interface
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "description", @description unless @description.empty?
        json.field "types", @types; json.field "operations", @operations
      end
    end
  end

  class ModuleNode
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "qualified", @qualified; json.field "context", @context
        json.field "parent", @parent unless @parent.empty?; json.field "implements", @implements unless @implements.empty?
        json.field "uses", @uses.to_a.sort unless @uses.empty?; json.field "files", @files unless @files.empty?
        json.field "modules", @modules unless @modules.empty?; json.field "entrypoints", @entrypoints.to_a.sort unless @entrypoints.empty?
      end
    end
  end

  class Context
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "description", @description unless @description.empty?
        json.field "exposes", @exposes.to_a.sort unless @exposes.empty?; json.field "interfaces", @interfaces
        json.field "modules", @modules
      end
    end
  end

  class Relation
    def to_json(json : JSON::Builder)
      json.object do
        json.field "from", @from; json.field "to", @to; json.field "via", @via unless @via.empty?; json.field "description", @description unless @description.empty?
      end
    end
  end

  class FileMapping
    def to_json(json : JSON::Builder)
      json.object do
        json.field "path", @path; json.field "node", @node unless @node.empty?; json.field "entrypoint", true if @entrypoint
        json.field "entrypoint_name", @entrypoint_name unless @entrypoint_name.empty?; json.field "explicit", true if @explicit; json.field "root_entrypoint", true if @root_entrypoint
      end
    end
  end

  class QualityRules
    def to_json(json : JSON::Builder)
      json.object { json.field "one_declaration_kind_per_file", true if @one_declaration_kind_per_file }
    end
  end

  class QualityPolicy
    def to_json(json : JSON::Builder)
      json.object do
        json.field "max_function_lines", @max_function_lines if @max_function_lines > 0
        json.field "max_cyclomatic_complexity", @max_cyclomatic_complexity if @max_cyclomatic_complexity > 0
        json.field "max_nesting_depth", @max_nesting_depth if @max_nesting_depth > 0
        json.field "max_parameters", @max_parameters if @max_parameters > 0
        json.field "max_file_lines", @max_file_lines if @max_file_lines > 0
        json.field "rules", @rules
      end
    end
  end

  class Architecture
    def to_json(json : JSON::Builder)
      json.object do
        json.field "name", @name; json.field "description", @description unless @description.empty?; json.field "implementation", @implementation
        json.field "contexts", @contexts; json.field "objects", @objects; json.field "modules", @modules; json.field "relations", @relations unless @relations.empty?
        json.field "files", @files unless @files.empty?; json.field "imports", @imports unless @imports.empty?; json.field "quality", @quality
      end
    end
  end

  class ImportDecl
    def to_json(json : JSON::Builder)
      json.object { json.field "symbol", @symbol; json.field "kind", @kind; json.field "path", @path }
    end
  end
end
