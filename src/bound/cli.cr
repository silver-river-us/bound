require "../bound"
require "./fireworks"

module Bound::Presentation::CLI
  extend self

  USAGE = "usage: bound check SPEC.bo | docs SPEC.bo | builder SOURCE_DIR OUTPUT.bo"

  def run(args = ARGV)
    case args.shift?
    when "check"
      path = spec_path(args)
      Bound.compile(path)
      puts "ok: #{path}"
    when "docs"
      path = spec_path(args)
      model = Bound.compile(path)
      notes = Bound::ArchitectureViews::Fireworks.explanations(model)
      base = path.rchop(".bo")
      File.write("#{base}.html", Bound::Render.html(model, notes))
      File.write("#{base}.md", Bound::Render.mermaid_markdown(model, notes))
      puts "wrote #{base}.md and #{base}.html"
    when "builder"
      raise ArgumentError.new(USAGE) unless args.size == 2 && File.directory?(args[0]) && File.extname(args[1]) == ".bo"
      raise ArgumentError.new("choose a new observed spec path") if File.exists?(args[1])
      puts "Inspect the source tree at #{File.expand_path(args[0]).inspect}."
      puts "Write the observed architecture to #{File.expand_path(args[1]).inspect}."
      puts {{ read_file("#{__DIR__}/../../docs/spec-builder.md") }}
      puts {{ read_file("#{__DIR__}/../../docs/bound-language.md") }}
    when nil, "help", "--help", "-h"
      puts USAGE
    else
      raise ArgumentError.new(USAGE)
    end
  rescue ex : Bound::Error
    location = ex.line > 0 ? " line #{ex.line}" : ""
    STDERR.puts "#{ex.code} #{ex.phase}#{location}: #{ex.message}"
    exit 1
  rescue ex : ArgumentError | File::Error
    STDERR.puts ex.message
    exit 1
  end

  private def spec_path(args) : String
    raise ArgumentError.new(USAGE) unless args.size == 1 && File.extname(args.first) == ".bo"
    args.first
  end
end
