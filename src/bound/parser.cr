module Bound
  module Specification
    module Parser
      extend self

      IDENT = /[A-Za-z_][A-Za-z0-9_]*/
      TYPE  = /[A-Za-z_][A-Za-z0-9_.]*(?:\[\])?/

      def parse(source : String) : Architecture
        lines = source.lines
        architecture : Architecture? = nil
        current : Context? = nil
        current_interface : Interface? = nil
        current_object : ObjectType? = nil
        module_stack = [] of ModuleNode
        inside_quality = false
        inside_quality_rules = false
        pending_description = ""
        index = 0
        while index < lines.size
          raw = lines[index]
          index += 1
          line_number = index
          line = raw.split("#", 2)[0].strip
          next if line.empty?
          if line == "\"\"\""
            description = [] of String
            closed = false
            while index < lines.size
              next_line = lines[index]
              index += 1
              if next_line.strip == "\"\"\""
                closed = true
                break
              end
              description << next_line.strip
            end
            raise syntax(line_number, "unclosed documentation block") unless closed
            pending_description = description.join("\n").strip
            next
          end
          if inside_quality_rules
            if line == "end"
              inside_quality_rules = false
            elsif line == "one_declaration_kind_per_file"
              architecture.not_nil!.quality.rules.one_declaration_kind_per_file = true
            else
              raise syntax(line_number, "expected quality rule or end")
            end
            next
          end
          if inside_quality
            if line == "end"
              inside_quality = false
            elsif line == "rules do"
              inside_quality_rules = true
            elsif match = /^(max_function_lines|max_cyclomatic_complexity|max_nesting_depth|max_parameters|max_file_lines)\s+([0-9]+)$/.match(line)
              value = match[2].to_i
              raise syntax(line_number, "quality limits must be positive integers") if value < 1
              quality = architecture.not_nil!.quality
              case match[1]
              when "max_function_lines"        then quality.max_function_lines = value
              when "max_cyclomatic_complexity" then quality.max_cyclomatic_complexity = value
              when "max_nesting_depth"         then quality.max_nesting_depth = value
              when "max_parameters"            then quality.max_parameters = value
              when "max_file_lines"            then quality.max_file_lines = value
              end
            else
              raise syntax(line_number, "expected quality rule or end")
            end
            next
          end
          if architecture.nil?
            match = /^architecture\s+(#{IDENT})\s+do$/.match(line)
            raise syntax(line_number, "expected architecture declaration") unless match
            architecture = Architecture.new(match[1], pending_description, Implementation.new, {} of String => Context, {} of String => ObjectType, {} of String => ModuleNode, [] of Relation, [] of FileMapping, [] of ImportDecl, QualityPolicy.new, Span.new(line_number, 1))
            pending_description = ""
            next
          end
          arch = architecture.not_nil!
          if current_object
            object = current_object.not_nil!
            if line == "end"
              current_object = nil
            elsif match = /^behavior\s+(#{IDENT})\(([^)]*)\)(?:\s+returns\s+(#{TYPE}))?$/.match(line)
              raise syntax(line_number, "values cannot declare behavior") if object.kind != "entity"
              raise syntax(line_number, "duplicate behavior") if object.operations.has_key?(match[1])
              object.operations[match[1]] = operation(match[1], match[2], match[3]?, line, pending_description, line_number)
              pending_description = ""
            elsif match = /^state\s+:(#{IDENT})\s+:(#{TYPE})$/.match(line)
              raise syntax(line_number, "duplicate state") if object.attributes.has_key?(match[1])
              object.attributes[match[1]] = Attribute.new(match[1], match[2], pending_description)
              pending_description = ""
            else
              raise syntax(line_number, "expected state or end")
            end
            next
          end
          if current.nil? && line == "end"
            return arch
          end
          if current.nil?
            if arch.implementation.language.empty?
              match = /^implementation\s+(#{IDENT}[A-Za-z0-9_+-]*)\s+\"([^\"]+)\"$/.match(line)
              raise syntax(line_number, "expected architecture implementation") unless match
              arch.implementation.language = match[1]
              arch.implementation.locator = match[2]
              next
            end
            raise syntax(line_number, "duplicate implementation") if line.starts_with?("implementation ")
            if match = /^entrypoint\s+:(#{IDENT})$/.match(line)
              arch.files << FileMapping.new("", "", true, match[1], true, true)
            elsif line == "quality do"
              inside_quality = true
            elsif match = /^import\s+(#{IDENT})\s+from\s+\"([^\"]*)\"$/.match(line)
              path = match[2]
              raise syntax(line_number, "import path must stay within the source tree") if path.empty? || Path[path].absolute? || Path[path].normalize.to_s.starts_with?("../")
              kind = Path[path].extension == ".bo" ? "contracts" : Path[path].extension == ".bom" ? "map" : ""
              raise syntax(line_number, "import #{path.inspect} must target a .bo or .bom file") if kind.empty?
              arch.imports << ImportDecl.new(match[1], kind, path)
            elsif match = /^(entity|value)\s+(#{IDENT})\s+do$/.match(line)
              raise syntax(line_number, "duplicate object") if arch.objects.has_key?(match[2])
              object = ObjectType.new(match[2], match[1], pending_description, {} of String => Attribute, {} of String => Operation, Span.new(line_number, 1))
              arch.objects[match[2]] = object
              current_object = object
              pending_description = ""
            elsif match = /^context\s+(#{IDENT})\s+do$/.match(line)
              raise syntax(line_number, "duplicate context") if arch.contexts.has_key?(match[1])
              exposes = Set(String).new
              context = Context.new(match[1], pending_description, [] of ImportDecl, exposes, {} of String => Interface, {} of String => ModuleNode, Span.new(line_number, 1))
              arch.contexts[match[1]] = context
              current = context
              pending_description = ""
            elsif match = /^(#{IDENT})\s*->\s*(#{IDENT})(?:\s+via\s+(#{IDENT}))?$/.match(line)
              arch.relations << Relation.new(match[1], match[2], match[3]?.to_s, pending_description, Span.new(line_number, 1))
              pending_description = ""
            else
              raise syntax(line_number, "expected architecture implementation, context, relationship, or end")
            end
            next
          end
          if current_interface
            interface = current_interface.not_nil!
            if line == "end"
              current_interface = nil
            elsif match = /^(entity|value)\s+(#{IDENT})\s+do$/.match(line)
              raise syntax(line_number, "duplicate interface type") if interface.types.has_key?(match[2])
              object = ObjectType.new(match[2], match[1], pending_description, {} of String => Attribute, {} of String => Operation, Span.new(line_number, 1))
              interface.types[match[2]] = object
              current_object = object
              pending_description = ""
            elsif match = /^behavior\s+(#{IDENT})\(([^)]*)\)(?:\s+returns\s+(#{TYPE}))?$/.match(line)
              raise syntax(line_number, "duplicate behavior") if interface.operations.has_key?(match[1])
              interface.operations[match[1]] = operation(match[1], match[2], match[3]?, line, pending_description, line_number)
              pending_description = ""
            else
              raise syntax(line_number, "expected entity, value, behavior, or end")
            end
            next
          end
          if module_stack.size > 0
            module_node = module_stack.last
            if line == "end"
              module_stack.pop
            elsif match = /^module\s+(#{IDENT})\s+do$/.match(line)
              child = add_module!(arch, current.not_nil!, module_node, match[1], line_number)
              module_stack << child
            elsif match = /^implements\s+(#{IDENT}(?:\.#{IDENT})*)$/.match(line)
              raise syntax(line_number, "duplicate implements") unless module_node.implements.empty?
              module_node.implements = match[1]
            elsif match = /^uses\s+(#{IDENT}(?:\.#{IDENT})*)$/.match(line)
              module_node.uses.add(match[1])
            elsif match = /^file\s+:(#{IDENT})$/.match(line)
              module_node.files << match[1]
            elsif match = /^files\s+\[([^]]*)\]$/.match(line)
              match[1].split(",").each do |atom|
                atom = atom.strip
                raise syntax(line_number, "invalid file atom #{atom.inspect}") unless /^:#{IDENT}$/.match(atom)
                module_node.files << atom[1..]
              end
            elsif match = /^entrypoint\s+(#{IDENT})(?:\s+\"([^\"]+)\")?$/.match(line)
              module_node.entrypoints.add(match[1])
              arch.files << FileMapping.new(match[2]?.to_s, module_node.qualified, true, match[1], true) unless match[2]?.nil?
            else
              raise syntax(line_number, "expected module, implements, uses, file, entrypoint, or end")
            end
            next
          end
          if line == "end"
            current = nil
            next
          end
          context = current.not_nil!
          if match = /^import\s+(#{IDENT})\s+from\s+\"([^\"]*)\"$/.match(line)
            kind = Path[match[2]].extension == ".bo" ? "contracts" : Path[match[2]].extension == ".bom" ? "map" : ""
            raise syntax(line_number, "invalid context import") if kind != "contracts"
            context.imports << ImportDecl.new(match[1], kind, match[2])
          elsif match = /^exposes\s+(#{IDENT})$/.match(line)
            context.exposes.add(match[1])
          elsif match = /^interface\s+(#{IDENT})\s+do$/.match(line)
            raise syntax(line_number, "duplicate interface") if context.interfaces.has_key?(match[1])
            interface = Interface.new(match[1], pending_description, {} of String => ObjectType, {} of String => Operation, Span.new(line_number, 1))
            context.interfaces[match[1]] = interface
            current_interface = interface
            pending_description = ""
          elsif match = /^module\s+(#{IDENT})\s+do$/.match(line)
            module_stack << add_module!(arch, context, nil, match[1], line_number)
          else
            raise syntax(line_number, "expected import, interface, module, exposes, or end")
          end
        end
        raise Error.new("unclosed architecture #{architecture.try(&.name) || ""}", "BND200", "parse", "", lines.size, 1)
      end

      def parse_file(path : String, visiting = Set(String).new) : Architecture
        absolute = File.expand_path(path)
        raise Error.new("cyclic Bound import: #{path}", "BND200", "parse", absolute) if visiting.includes?(absolute)
        visiting.add(absolute)
        source = File.read(absolute)
        architecture = begin
          parse(source)
        rescue ex : Error
          # Contract fragments are intentionally smaller than an architecture:
          # they contain one interface and are imported into a context. Wrap
          # those files in a synthetic architecture so the same model/validator
          # can be used for both forms.
          if ex.message == "expected architecture declaration" && (fragment = /interface\s+(#{IDENT})\s+do/.match(source))
            parse_fragment(source, fragment[1])
          elsif ex.message == "expected architecture declaration" && /(?:^|\n)\s*module\s+#{IDENT}\s+do/.match(source)
            raise syntax(1, "contract fragments may only contain imports and interfaces")
          else
            raise ex
          end
        end
        architecture.imports.each do |decl|
          imported_path = File.join(File.dirname(absolute), decl.path)
          if decl.kind == "map"
            name, mappings = parse_map(File.read(imported_path))
            raise Error.new("map #{decl.path} defines #{name}, imported as #{decl.symbol}", "BND200", "parse", imported_path) unless name == decl.symbol
            architecture.files.concat(mappings)
          else
            imported = parse_file(imported_path, visiting)
            raise Error.new("architecture #{decl.path} defines #{imported.name}, imported as #{decl.symbol}", "BND200", "parse", imported_path) unless imported.name == decl.symbol
            imported.contexts.each { |name, value| raise Error.new("duplicate context #{name}", "BND200", "parse") if architecture.contexts.has_key?(name); architecture.contexts[name] = value }
            imported.objects.each { |name, value| raise Error.new("duplicate object #{name}", "BND200", "parse") if architecture.objects.has_key?(name); architecture.objects[name] = value }
            imported.modules.each { |name, value| raise Error.new("duplicate module #{name}", "BND200", "parse") if architecture.modules.has_key?(name); architecture.modules[name] = value }
            architecture.relations.concat(imported.relations)
            architecture.files.concat(imported.files)
          end
        end
        architecture.contexts.each_value do |context|
          context.imports.each do |decl|
            imported = parse_file(File.join(File.dirname(absolute), decl.path), visiting)
            source = imported.contexts.values.first?
            contract = source.try(&.interfaces[decl.symbol]?)
            raise Error.new("fragment #{decl.path} does not define interface #{decl.symbol}", "BND200", "parse") unless contract
            needed = Set(String).new([decl.symbol])
            loop do
              added = false
              needed.to_a.each do |interface_name|
                source.try(&.interfaces[interface_name]?).try do |candidate|
                  candidate.operations.each_value do |op|
                    (op.parameters.map(&.type) + [op.returns]).each do |type|
                      base = type.split(".")[0]
                      if source.not_nil!.interfaces.has_key?(base) && needed.add?(base)
                        added = true
                      end
                    end
                  end
                end
              end
              break unless added
            end
            needed.each do |interface_name|
              source.try(&.interfaces[interface_name]?).try { |value| context.interfaces[interface_name] = value }
            end
          end
          context.imports.clear
        end
        visiting.delete(absolute)
        architecture
      end

      def parse_map(source : String) : {String, Array(FileMapping)}
        name = ""
        mappings = [] of FileMapping
        source.lines.each_with_index do |raw, index|
          line = raw.split("#", 2)[0].strip
          next if line.empty?
          if name.empty?
            match = /^map\s+(#{IDENT})\s+do$/.match(line)
            raise syntax(index + 1, "expected map declaration") unless match
            name = match[1]
          elsif line == "end"
            return {name, mappings}
          elsif match = /^entrypoint\s+(#{IDENT})\s+\"([^\"]+)\"\s*->\s*(#{IDENT}(?:\.#{IDENT})*)$/.match(line)
            mappings << FileMapping.new(match[2], match[3], true, match[1], true)
          elsif match = /^\"([^\"]+)\"\s*->\s*(#{IDENT}(?:\.#{IDENT})*)$/.match(line)
            mappings << FileMapping.new(match[1], match[2], false, "", true)
          else
            raise syntax(index + 1, "expected file mapping, entrypoint, or end")
          end
        end
        raise Error.new("unclosed map #{name}", "BND200", "parse")
      end

      private def operation(name : String, parameters_source : String, returns : String?, line : String, description : String, _line_number : Int32) : Operation
        params = [] of Parameter
        names = Set(String).new
        parameters_source.strip.split(",").each do |part|
          next if part.strip.empty?
          fields = part.strip.split
          raise Error.new("invalid behavior parameter #{part.inspect}", "BND200", "parse") unless fields.size == 2 && /^#{IDENT}$/.match(fields[0]) && /^#{TYPE}$/.match(fields[1])
          raise Error.new("duplicate behavior parameter #{fields[0]}", "BND200", "parse") if names.includes?(fields[0])
          names.add(fields[0]); params << Parameter.new(fields[0], fields[1])
        end
        Operation.new(name, line.sub("behavior #{name}", "").strip, description, params, returns.to_s)
      end

      private def parse_fragment(source : String, expected_name : String? = nil) : Architecture
        fragment = /interface\s+(#{IDENT})\s+do/.match(source)
        raise syntax(1, "expected interface fragment") unless fragment
        name = expected_name || fragment[1]
        parse("architecture #{name} do\nimplementation crystal \".\"\ncontext #{name} do\n#{source}\nend\nend\n")
      end

      private def add_module!(architecture : Architecture, context : Context, parent : ModuleNode?, name : String, line : Int32) : ModuleNode
        qualified = parent ? "#{parent.not_nil!.qualified}.#{name}" : (name == context.name ? context.name : "#{context.name}.#{name}")
        children = parent ? parent.not_nil!.modules : context.modules
        raise syntax(line, "duplicate module") if children.has_key?(name) || architecture.modules.has_key?(qualified)
        if children.keys.any? { |existing| Conventional.folder(existing) == Conventional.folder(name) }
          raise syntax(line, "module #{name} folder name collides with a sibling module")
        end
        uses = Set(String).new
        entrypoints = Set(String).new
        mod = ModuleNode.new(name, qualified, context.name, parent.try(&.qualified) || "", "", uses, [] of String, {} of String => ModuleNode, entrypoints, Span.new(line, 1))
        children[name] = mod
        architecture.modules[qualified] = mod
        mod
      end

      private def syntax(line : Int32, message : String) : Error
        Error.new(message, "BND200", "parse", "", line, 1)
      end
    end
  end

  alias Parser = Specification::Parser
end
