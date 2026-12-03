require "spec"
require "../src/bound"
require "../src/bound/fireworks"

describe Bound::ArchitectureViews::Fireworks do
  it "reads explanations by view id and renders provider text literally" do
    model = Bound::Parser.parse("architecture Example do\nend").validate!
    ids = Bound::Render.sections(model).map { |view| view[1] }
    content = ids.to_h { |id| {id, "<script>example</script>"} }.to_json
    body = {choices: [{message: {content: content}}]}.to_json
    notes = Bound::ArchitectureViews::Fireworks.parse(body, ids)
    Bound::Render.html(model, notes).should contain("&lt;script&gt;example&lt;/script&gt;")
    Bound::Render.mermaid_markdown(model, notes).should_not contain("<script>")
  end
end
