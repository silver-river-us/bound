require "file_utils"
require "spec"
require "../src/bound"
describe Bound do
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
    program = Bound.compile("/tmp/bound-spec/main.bo")
    program.contexts["App"].not_nil!.interfaces.has_key?("Report").should be_true
  ensure
    FileUtils.rm_rf("/tmp/bound-spec")
  end

  it "renders Mermaid and HTML documentation" do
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

  it "rejects an undefined contract before implementation" do
    model = Bound::Parser.parse("architecture Shop do\ncontext Orders do\nexposes Missing\nend\nend")
    expect_raises(Bound::Error, /undefined interface Missing/) { model.validate! }
  end
end
