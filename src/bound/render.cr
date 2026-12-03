require "ecr"

module Bound
  module ArchitectureViews
    module Render
      extend self

      def sections(a : Architecture)
        [
          {"Context relationships", "context-relationships", context_diagram(a), "Follow the arrows from each context to the contracts it depends on."},
          {"Component view", "component-view", component_diagram(a), "Each group pairs a context with the interfaces it exposes."},
          {"Interaction view", "interaction-view", interaction_diagram(a), "Read across the participants to trace the declared dependencies."},
          {"Contracts and modules", "contracts-and-modules", contract_diagram(a), "Trace which modules implement each contract and which modules use it."},
          {"Domain model", "domain-model", domain_diagram(a), "Explore the domain types, their state, and the behaviors they expose."},
          {"Source ownership", "source-ownership", source_diagram(a), "Open the file inventory to trace a module back to its implementation."},
        ]
      end

      def mermaid_markdown(a : Architecture, notes = {} of String => String) : String
        String.build do |b|
          b << "# Architecture: #{a.name}\n\n"
          b << "#{a.description}\n\n" unless a.description.empty?
          b << "Implementation: `#{a.implementation.language}` at `#{a.implementation.locator}`\n\n" unless a.implementation.language.empty?
          a.contexts.each_value do |context|
            b << "## #{context.name}\n\n#{context.description}\n\n" unless context.description.empty?
          end
          sections(a).each do |title, id, source, _|
            b << "## #{title}\n\n"
            if note = notes[id]?
              # Treat provider output as literal Markdown text.
              b << note.gsub(/[^\p{L}\p{N}\s]/) { |char| "&##{char[0].ord};" } << "\n\n"
            end
            b << "```mermaid\n#{source}```\n\n"
            b << source_inventory_markdown(a) if id == "source-ownership"
          end
        end.rstrip + "\n"
      end

      def validate_mermaid(a : Architecture)
        sections(a).each do |_, _, source, _|
          raise Error.new("Mermaid diagram has no renderable declarations", "BND500", "render") if source.lines.size < 2
        end
      end

      def html(a : Architecture, notes = {} of String => String) : String
        views = sections(a)
        ECR.render("#{__DIR__}/views/document.ecr")
      end

      private def context_diagram(a : Architecture) : String
        String.build do |b|
          b << "classDiagram\n"
          if a.contexts.empty?
            b << "  class context_none[\"No contexts declared\"]\n"
          else
            a.contexts.keys.sort.each { |name| b << "  class context_#{id(name)}[\"#{text(name)}\"]\n" }
            a.relations.each { |r| b << "  context_#{id(r.from)} --> context_#{id(r.to)} : #{text(r.via.empty? ? "depends on" : r.via)}\n" }
          end
        end
      end

      private def component_diagram(a : Architecture) : String
        String.build do |b|
          b << "flowchart LR\n"
          if a.contexts.empty?
            b << "  component_none[\"No contexts declared\"]\n"
          else
            a.contexts.keys.sort.each do |name|
              b << "  subgraph component_context_#{id(name)}[\"#{text(name)}\"]\n"
              b << "    component_#{id(name)}[\"#{text(name)}\"]\n"
              a.contexts[name].interfaces.keys.sort.each { |interface_name| b << "    port_#{id(name)}_#{id(interface_name)}([\"#{text(interface_name)}\"])\n    component_#{id(name)} -. exposes .-> port_#{id(name)}_#{id(interface_name)}\n" }
              b << "  end\n"
            end
            a.relations.each { |r| b << "  component_#{id(r.from)} -->|\"#{text(r.via)}\"| component_#{id(r.to)}\n" }
          end
        end
      end

      private def interaction_diagram(a : Architecture) : String
        String.build do |b|
          b << "sequenceDiagram\n"
          if a.relations.empty?
            participants = Set(String).new
            edges = [] of {String, String, String}
            a.modules.keys.sort.each do |name|
              mod = a.modules[name]
              source = "module_#{id(name)}"
              participants.add("  participant #{source} as #{text(name)}")
              mod.uses.to_a.sort.each do |dependency|
                target = dependency_target(a, mod, dependency)
                if target
                  target_id, label = target
                  participants.add("  participant #{target_id} as #{text(label)}")
                  edges << {source, target_id, label}
                end
              end
            end
            if edges.empty?
              b << "  participant architecture as #{text(a.name)}\n  architecture->>architecture: no declared relationships\n"
            else
              participants.each { |line| b << "#{line}\n" }
              edges.each { |from, to, label| b << "  #{from}->>#{to}: uses #{text(label)}\n" }
            end
          else
            a.contexts.keys.sort.each { |name| b << "  participant participant_#{id(name)} as #{text(name)}\n" }
            a.relations.each { |r| b << "  participant_#{id(r.from)}->>participant_#{id(r.to)}: #{text(r.via.empty? ? "depends on" : r.via)}\n" }
          end
        end
      end

      private def contract_diagram(a : Architecture) : String
        String.build do |b|
          b << "classDiagram\n"
          a.contexts.keys.sort.each do |name|
            context = a.contexts[name]
            context.interfaces.keys.sort.each do |interface_name|
              contract = context.interfaces[interface_name]
              b << "  class interface_#{id(name)}_#{id(interface_name)}[\"#{text(interface_name)}\"] {\n"
              contract.operations.keys.sort.each do |op_name|
                op = contract.operations[op_name]
                params = op.parameters.map { |parameter| "#{parameter.name} #{parameter.type}" }.join(", ")
                signature = "#{op.name}(#{params})"
                signature += " : #{op.returns}" unless op.returns.empty?
                b << "    +#{text(signature)}\n"
              end
              b << "  }\n"
            end
          end
          a.modules.keys.sort.each do |name|
            mod = a.modules[name]
            b << "  class module_#{id(name)}[\"#{text(name)}\"]\n"
            b << "  module_#{id(name)} ..|> interface_#{id(mod.context)}_#{id(mod.implements)} : implements\n" unless mod.implements.empty?
            mod.uses.to_a.sort.each do |dependency|
              if target = dependency_target(a, mod, dependency)
                b << "  module_#{id(name)} ..> #{target[0]} : uses\n"
              end
            end
          end
        end
      end

      private def domain_diagram(a : Architecture) : String
        String.build do |b|
          b << "classDiagram\n"
          has_interface_types = a.contexts.values.any? { |context| context.interfaces.values.any? { |contract| !contract.types.empty? } }
          if a.objects.empty? && !has_interface_types
            b << "  class object_none[\"No domain types declared\"]\n"
          else
            a.objects.keys.sort.each do |name|
              object = a.objects[name]
              b << "  class object_#{id(name)}[\"#{text(name)}\"] {\n"
              object.attributes.keys.sort.each { |attribute| b << "    +#{text(attribute)} : #{text(object.attributes[attribute].type)}\n" }
              object.operations.keys.sort.each { |operation| b << "    +#{text(operation)}()\n" }
              b << "  }\n"
              object.attributes.each do |attribute_name, attribute|
                target = a.objects[attribute.type]?
                b << "  object_#{id(name)} --> object_#{id(target.not_nil!.name)} : #{text(attribute_name)}\n" if target
              end
            end
            a.contexts.keys.sort.each do |context_name|
              a.contexts[context_name].interfaces.keys.sort.each do |interface_name|
                contract = a.contexts[context_name].interfaces[interface_name]
                contract.types.keys.sort.each do |type_name|
                  object = contract.types[type_name]
                  qualified = "#{context_name}.#{interface_name}.#{type_name}"
                  b << "  class object_#{id(qualified)}[\"#{text(qualified)}\"] {\n"
                  object.attributes.keys.sort.each { |attribute| b << "    +#{text(attribute)} : #{text(object.attributes[attribute].type)}\n" }
                  object.operations.keys.sort.each { |operation| b << "    +#{text(operation)}()\n" }
                  b << "  }\n"
                end
              end
            end
          end
        end
      end

      private def source_diagram(a : Architecture) : String
        String.build do |b|
          b << "flowchart TB\n"
          if a.files.empty?
            b << "  source_none[\"No source mappings declared\"]\n"
          else
            b << "  classDef sourceModule fill:#f8fafc,stroke:#64748b,color:#0f172a\n"
            root_files = a.files.select { |file| File.dirname(file.path) == "." }.sort_by(&.path)
            unless root_files.empty?
              b << "  subgraph source_module_root[\"#{text(a.name)} (root)\"]\n"
              b << "    source_root_count([\"#{root_files.size} root files\"]):::sourceModule\n"
              root_files.each do |file|
                b << "    %% file_#{id(file.path)} #{text(file.path)} belongs to #{text(file.node.empty? ? "root" : file.node)}\n"
              end
              b << "  end\n"
            end
            a.contexts.keys.sort.each do |context_name|
              modules = a.modules.values.select do |mod|
                mod.context == context_name && a.files.any? { |file| file.node == mod.qualified && File.dirname(file.path) != "." }
              end.sort_by(&.qualified)
              next if modules.empty?
              b << "  subgraph source_context_#{id(context_name)}[\"#{text(context_name)}\"]\n"
              modules.each do |mod|
                files = a.files.select { |file| file.node == mod.qualified && File.dirname(file.path) != "." }.sort_by(&.path)
                file_word = files.size == 1 ? "file" : "files"
                b << "    subgraph source_module_#{id(mod.qualified)}[\"#{text(mod.qualified)}\"]\n"
                b << "      source_count_#{id(mod.qualified)}([\"#{files.size} #{file_word}\"]):::sourceModule\n"
                files.each do |file|
                  b << "      %% file_#{id(file.path)} #{text(file.path)} belongs to #{text(mod.qualified)}\n"
                end
                b << "    end\n"
              end
              b << "  end\n"
            end
          end
        end
      end

      private def source_inventory_markdown(a : Architecture) : String
        String.build do |b|
          b << "### Mapped files\n\n"
          b << "| Owner | Files |\n| --- | --- |\n"
          source_rows(a).each do |owner, files|
            b << "| `#{owner}` | #{files.map { |file| "`#{file}`" }.join(", ")} |\n"
          end
          b << "\n"
        end
      end

      private def source_inventory_html(a : Architecture) : String
        count = a.files.size
        String.build do |b|
          b << "<details class=\"source-inventory\"><summary>Show #{count} mapped files</summary><table><thead><tr><th>Owner</th><th>Files</th></tr></thead><tbody>"
          source_rows(a).each do |owner, files|
            b << "<tr><th>#{escape(owner)}</th><td>#{files.map { |file| "<code>#{escape(file)}</code>" }.join(" ")}</td></tr>"
          end
          b << "</tbody></table></details>"
        end
      end

      private def source_rows(a : Architecture) : Array({String, Array(String)})
        grouped = Hash(String, Array(String)).new { |hash, key| hash[key] = [] of String }
        a.files.sort_by(&.path).each do |file|
          owner = file.node.empty? ? "root" : file.node
          grouped[owner] << file.path
        end
        grouped.keys.sort.map { |owner| {owner, grouped[owner]} }
      end

      private def id(value : String) : String
        value.gsub(/[^A-Za-z0-9_]/, "_")
      end

      private def text(value : String) : String
        value.gsub('"', "'").gsub("\n", " ")
      end

      private def escape(value : String) : String
        value.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;").gsub('"', "&quot;")
      end

      private def dependency_target(a : Architecture, mod : ModuleNode, dependency : String) : {String, String}?
        if a.modules.has_key?(dependency)
          return {"module_#{id(dependency)}", dependency}
        end
        if sibling = a.modules["#{mod.qualified}.#{dependency}"]?
          return {"module_#{id(sibling.qualified)}", sibling.qualified}
        end
        if local = a.contexts[mod.context]?.try(&.interfaces[dependency]?)
          return {"interface_#{id(mod.context)}_#{id(local.name)}", local.name}
        end
        parts = dependency.split(".")
        if parts.size == 2 && (context = a.contexts[parts[0]]?) && (contract = context.interfaces[parts[1]]?)
          return {"interface_#{id(parts[0])}_#{id(parts[1])}", contract.name}
        end
        nil
      end
    end
  end

  alias Render = ArchitectureViews::Render
end
