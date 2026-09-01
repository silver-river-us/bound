require "spec"
require "../src/bound"
require "../src/bound/parser"
require "../src/bound/compiler"
require "../src/bound/format"
require "../src/bound/render"
require "../src/bound/analyzer"
require "../src/bound/lsp"

describe Bound do
  it "exposes screaming capability namespaces through the facade" do
    Bound::Specification::Parser.should eq(Bound::Parser)
    Bound::Specification::Formatter.should eq(Bound::Formatter)
    Bound::Specification::Architecture.should eq(Bound::Architecture)
    Bound::Compilation::Program.should eq(Bound::Program)
    Bound::SourceAnalysis::Analyzer.should eq(Bound::Analyzer)
    Bound::ArchitectureViews::Render.should eq(Bound::Render)
    Bound::Editor::LSP.should eq(Bound::LSP)
    Bound::Diagnostics::Error.should eq(Bound::Error)
  end

  it "normalizes Crystal as a supported implementation language" do
    Bound::Specification::Languages.extension_for("Crystal").should eq(".cr")
    architecture = Bound::Parser.parse("architecture Example do\nimplementation Crystal \".\"\nend\n")
    architecture.validate!
    architecture.implementation.language.should eq("crystal")
  end

  it "parses and validates a small architecture" do
    source = <<-BO
    architecture Example do
      implementation crystal "."
      context Web do
        module Web do
          files [:router]
        end
      end
    end
    BO
    architecture = Bound::Parser.parse(source)
    architecture.validate!
    architecture.contexts.keys.should eq(["Web"])
    architecture.files.first.path.should eq("web/router.cr")
  end

  it "supports interface fragments imported by an architecture" do
    Dir.mkdir_p("/tmp/bound-spec")
    File.write("/tmp/bound-spec/report.bo", "interface Report do\n  behavior render() returns string\nend\n")
    File.write("/tmp/bound-spec/main.bo", "architecture Main do\nimplementation crystal \".\"\ncontext App do\n  import Report from \"report.bo\"\n  exposes Report\nend\nend\n")
    program = Bound.compile("/tmp/bound-spec/main.bo", Bound::Options.new(true))
    program.architecture.contexts["App"].not_nil!.interfaces.has_key?("Report").should be_true
  ensure
    FileUtils.rm_rf("/tmp/bound-spec")
  end

  it "renders Mermaid and HTML reviews" do
    architecture = Bound::Parser.parse("architecture Example do\nimplementation crystal \".\"\ncontext Web do\n  module Web do\n  end\nend\nend\n")
    mermaid = Bound::Render.mermaid_markdown(architecture)
    mermaid.should contain("```mermaid")
    Bound::Render.validate_mermaid(architecture)
    Bound::Render.html(architecture).should contain("mermaid")
  end

  it "renders source ownership as module counts with an expandable file inventory" do
    architecture = Bound::Parser.parse("architecture Example do\nimplementation crystal \".\"\ncontext Web do\n  module Web do\n    files [:router]\n  end\nend\nend\n")
    architecture.validate!
    markdown = Bound::Render.mermaid_markdown(architecture)
    markdown.should contain("source_module_Web[\"Web\"]")
    markdown.should contain("source_count_Web([\"1 file\"])")
    markdown.should contain("### Mapped files")
    markdown.should contain("web/router.cr")
    Bound::Render.html(architecture).should contain("source-inventory")
  end

  it "returns diagnostics for invalid editor buffers" do
    diagnostics = Bound::LSP.analyze("architecture Broken do\n")
    diagnostics.size.should eq(1)
    diagnostics.first["source"].as_s.should eq("bound")
  end

  it "formats architecture source" do
    formatted = Bound::Formatter.format("architecture Example do\nimplementation crystal \".\"\nend\n")
    formatted.should contain("  implementation crystal")
  end
end
