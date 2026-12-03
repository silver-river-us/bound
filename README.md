# Bound

A `.bo` file describes the architecture agents should implement. Bound checks contracts and dependencies and generates architecture documentation. An agent can independently describe the implementation in a second spec for comparison.

## From design to implementation

1. Write `architecture/intended.bo`. Define responsibilities as contexts, expose their interfaces, and declare dependencies. A design can precede the source tree.
2. Run `bound check architecture/intended.bo` and `bound docs architecture/intended.bo`. Give the spec to the implementing agent. The generated Markdown and HTML include context, component, contract, domain, and source ownership views.
3. After implementation, run `bound builder ./src architecture/observed.bo`. Give its output to a coding agent with access to the checkout. The command prints a self-contained assignment and grammar. The agent reads the actual code, writes the observed spec, and checks it.
4. Give both specs to a comparison agent. Ask which responsibilities, exposed interfaces, and dependencies differ, and for the code evidence behind each difference. Compiler diagnostics identify invalid architecture declarations in either spec.

## First spec

```bo
architecture Shop do
  context Checkout do
  end
  context Inventory do
    interface Stock do
      behavior available(sku string) returns bool
    end
    exposes Stock
  end
  Checkout -> Inventory via Stock
end
```

Use Crystal 1.21 or later. From this checkout run `./bound`, or build the CLI with `shards build` and put `bin/bound` on your PATH. Run `crystal spec` for the tests.

The [language reference](docs/bound-language.md) describes the grammar and rules. The [AICop example](examples/aicop/aicop.bo) includes a source map for an existing application.

For an example of the reverse direction, see the [observed spec for Bound itself](examples/bound/observed.bo). Its context descriptions cite the code behind each responsibility.

## Runnable examples

| Codebase | Comparison |
|---|---|
| [Python checkout](examples/checkout-python) | Checkout reserves inventory through the specified contract. One unit yields one confirmation followed by an unavailable result. |
| [Ruby shipping](examples/shipping-ruby) | The intended design depends on Rates. The implementation also calls Receipts to format the quote. Both specs compile, and the extra dependency appears in the observed view. |

Each directory includes the source, an `intended.bo`, and an agent-authored `observed.bo` with code references. Run `spec/example_workflows.sh` with Crystal, Python 3, and Ruby to execute the programs, check both spec pairs, render their docs, and verify the compiler diagnostic for a broken contract.

The HTML theme picker switches the page and diagrams between Forest (default), Midnight, and Sand. The browser remembers your selection when local storage is available.

### Optional Fireworks explanations

Set `FIREWORKS_API_KEY` when running `bound docs` to include a short, architecture-specific explanation before each diagram in HTML and Markdown. Bound sends the architecture name, descriptions, and diagram definitions (including declared paths and symbols) in one server-side request. The credential stays out of the generated files. Set `FIREWORKS_MODEL` to select a Fireworks model or deployment that supports JSON output. The default is `accounts/fireworks/models/kimi-k2p5`. Without a key, or if the request fails, Bound generates the views locally with built-in HTML captions.
