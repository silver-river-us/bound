require "../bound"
require "./json"
require "./parser"
require "./compiler"
require "./format"
require "./analyzer"
require "./render"

module Bound
  module Presentation
    module CLI
      extend self

      def run(args = ARGV)
        command = args.shift?
        case command
        when "compile"                    then compile(args)
        when "check"                      then check(args)
        when "fmt"                        then format(args)
        when "init"                       then init(args)
        when "review"                     then review(args)
        when "doctor"                     then doctor(args)
        when "diff"                       then diff(args)
        when "version", "--version", "-v" then puts VERSION
        when "help", "--help", "-h", nil  then usage
        else                                   fail "unknown command: #{command}"
        end
      rescue ex : Error
        STDERR.puts "bound: #{ex.message}"
        exit 1
      rescue ex
        STDERR.puts "bound: #{ex.message}"
        exit 1
      end

      private def compile(args)
        design_only, path = parse_path_flags(args, Set{"--design-only"})
        fail "usage: bound compile [--design-only] <file.bo>" if path.nil?
        puts Bound.compile(path.not_nil!, Options.new(design_only)).to_json
      end

      private def check(args)
        design_only, path = parse_path_flags(args, Set{"--design-only", "--watch", "--json"})
        json = args.includes?("--json")
        watch = args.includes?("--watch")
        fail "usage: bound check [--design-only] [--watch] [--json] <file.bo>" if path.nil?
        watch_check(path.not_nil!, design_only, json) if watch
        begin
          Bound.compile(path.not_nil!, Options.new(design_only))
          puts(json ? {"ok" => true}.to_json : "ok: #{path}")
        rescue ex : Error
          if json
            puts({"ok" => false, "diagnostics" => [JSON.parse(ex.to_json)]}.to_json)
          else
            raise ex
          end
          exit 1
        end
      end

      private def watch_check(path : String, design_only : Bool, json : Bool)
        last_modified = Time.unix(0)
        loop do
          modified = File.info(path).modification_time
          if modified > last_modified
            last_modified = modified
            puts "checking #{path}" unless json
            begin
              Bound.compile(path, Options.new(design_only))
              puts(json ? {"ok" => true}.to_json : "ok: #{path}")
            rescue ex : Error
              if json
                puts({"ok" => false, "diagnostics" => [JSON.parse(ex.to_json)]}.to_json)
              else
                STDERR.puts "bound: #{ex.message}"
              end
            end
          end
          sleep 0.5.seconds
        end
      end

      private def format(args)
        write = args.includes?("-w")
        check_only = args.includes?("--check")
        path = args.reject { |arg| arg == "-w" || arg == "--check" }.first?
        fail "usage: bound fmt [-w|--check] <file.bo>" if path.nil?
        source = File.read(path.not_nil!)
        formatted = Formatter.format(source)
        if check_only
          fail "file is not formatted: #{path}" unless source == formatted
        elsif write
          File.write(path.not_nil!, formatted)
        else
          print formatted
        end
      end

      private def init(args)
        force = args.includes?("--force")
        directory = args.reject { |arg| arg == "--force" }.first? || "."
        Dir.mkdir_p(directory)
        path = File.join(directory, "architecture.bo")
        fail "#{path} already exists (use --force to replace it)" if File.exists?(path) && !force
        File.write(path, "\"\"\"\nDescribe the architecture and its boundaries here.\n\"\"\"\narchitecture Example do\n  implementation crystal \".\"\n\n  context Boundary do\n  end\nend\n")
        puts "created #{path}"
      end

      private def review(args)
        no_open = args.includes?("--no-open")
        design_only, path = parse_path_flags(args, Set{"--design-only", "--no-open"})
        fail "usage: bound review [--no-open] [--design-only] <file.bo>" if path.nil?
        program = Bound.compile(path.not_nil!, Options.new(design_only))
        Render.validate_mermaid(program.architecture)
        base = File.join(File.dirname(path.not_nil!), File.basename(path.not_nil!, ".bo"))
        html_path = "#{base}.html"
        markdown_path = "#{base}.md"
        File.write(html_path, Render.html(program.architecture))
        File.write(markdown_path, Render.mermaid_markdown(program.architecture))
        unless no_open
          opener = {% if flag?(:darwin) %}"open"{% elsif flag?(:win32) %}"cmd"{% else %}"xdg-open"{% end %}
          Process.run(opener, [html_path], output: Process::Redirect::Close, error: Process::Redirect::Close)
        end
        puts "validated Mermaid diagrams\nwrote HTML architecture review #{html_path}\nwrote Markdown architecture review #{markdown_path}"
      end

      private def doctor(args)
        json = args.includes?("--json")
        location = args.reject { |arg| arg == "--json" }.first? || "."
        path = File.directory?(location) ? File.join(location, "architecture.bo") : location
        checks = [] of Hash(String, String)
        if File.exists?(path)
          checks << {"name" => "architecture", "status" => "ok", "message" => path}
          begin
            program = Bound.compile(path, Options.new(true))
            checks << {"name" => "model", "status" => "ok", "message" => "architecture parses and validates"}
            status = File.directory?(program.source_root) ? "ok" : "warning"
            checks << {"name" => "implementation", "status" => status, "message" => program.source_root}
          rescue ex : Error
            checks << {"name" => "model", "status" => "error", "message" => ex.message.to_s}
          end
        else
          checks << {"name" => "architecture", "status" => "error", "message" => "no architecture.bo found at #{path}"}
        end
        if executable = Process.find_executable("bound-lsp")
          checks << {"name" => "lsp", "status" => "ok", "message" => "bound-lsp is available at #{executable}"}
        else
          checks << {"name" => "lsp", "status" => "warning", "message" => "bound-lsp is not available on PATH"}
        end
        result = {"ok" => checks.none? { |item| item["status"] == "error" }, "path" => File.expand_path(path), "checks" => checks}
        if json
          puts result.to_json
        else
          puts "Bound doctor (#{result["path"]})"
          checks.each { |item| puts "#{item["status"].ljust(7)} #{item["name"]}: #{item["message"]}" }
        end
        exit 1 unless result["ok"]
      end

      private def diff(args)
        json = args.includes?("--json")
        paths = args.reject { |arg| arg == "--json" }
        fail "usage: bound diff [--json] <before.bo> <after.bo>" unless paths.size == 2
        before = Bound.compile(paths[0], Options.new(true)).architecture
        after = Bound.compile(paths[1], Options.new(true)).architecture
        result = {
          "contexts"      => section(before.contexts.keys, after.contexts.keys, before.contexts, after.contexts),
          "modules"       => section(before.modules.keys, after.modules.keys, before.modules, after.modules),
          "relationships" => section(before.relations.map { |r| "#{r.from} -> #{r.to} via #{r.via}" }, after.relations.map { |r| "#{r.from} -> #{r.to} via #{r.via}" }),
        }
        if json
          puts result.to_json
        else
          puts "Architecture diff: #{paths[0]} -> #{paths[1]}"
          result.each { |name, value| print_section(name, value) }
        end
      end

      private def parse_path_flags(args, flags : Set(String)) : {Bool, String?}
        design_only = args.includes?("--design-only")
        path = args.reject { |arg| flags.includes?(arg) }.first?
        {design_only, path}
      end

      private def section(before : Array(String), after : Array(String))
        {"added" => (after - before).sort, "removed" => (before - after).sort, "changed" => [] of String}
      end

      private def section(before : Array(String), after : Array(String), before_values, after_values)
        changed = (before & after).select do |name|
          before_values[name].to_json != after_values[name].to_json
        end.sort
        {"added" => (after - before).sort, "removed" => (before - after).sort, "changed" => changed}
      end

      private def print_section(name, value)
        added = value["added"].as(Array(String))
        removed = value["removed"].as(Array(String))
        changed = value["changed"].as(Array(String))
        return if added.empty? && removed.empty? && changed.empty?
        puts "#{name.capitalize}:"
        added.each { |item| puts "  + #{item}" }
        removed.each { |item| puts "  - #{item}" }
        changed.each { |item| puts "  ~ #{item}" }
      end

      private def usage
        STDERR.puts <<-USAGE
      usage: bound <command> [options]

      commands:
        init       scaffold an architecture.bo file
        check      validate an architecture, optionally with --watch or --json
        compile    emit the resolved compiler IR as JSON
        fmt        format a .bo file, or check formatting in CI
        review     validate Mermaid and generate HTML and Markdown reviews
        doctor     diagnose workspace and editor setup
        diff       compare two architecture specifications
        version    print the Bound version
      USAGE
        exit 2
      end

      private def fail(message : String)
        raise Error.new(message, "BND000", "cli")
      end
    end
  end

  alias CLI = Presentation::CLI
end
