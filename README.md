# Bound

Bound is a language-neutral architecture contract language.

Its own implementation is exposed through a `Bound` facade whose screaming
namespaces describe the product capabilities: `Specification`, `Compilation`,
`SourceAnalysis`, `ArchitectureViews`, `Presentation`, and `Editor`. See the
[repository architecture guide](docs/repository-architecture.md) for package
responsibilities and dependency direction.

It declares contexts, one architecture-level implementation target, exposed
contracts, and allowed relationships. The first implementation validates the
model and renders a Structurizr DSL workspace. An implementation target has a
language and a root locator, so another architecture can be realized in Crystal,
Rust, Python, TypeScript, or another backend without leaking implementation
paths into its domain model.

Triple-quoted blocks are documentation nodes. A block immediately before an
architecture, context, interface, behavior, or relationship is stored on that
AST node and can be rendered by future documentation backends.

## DDD vocabulary

Bound uses DDD-oriented terms for domain design:

- `entity` represents something with identity and a lifecycle. Two entities
  with equal state may still be different entities.
- `value` represents something defined entirely by its contents. Equal values
  are interchangeable and are generally immutable or replaced as a whole.
- `state` declares the data that makes up an entity or value. In DDD, state is
  the collection of attributes; `state` is the architectural keyword in Bound.
- `behavior` declares what an entity or interface can do. Entities may declare
  behavior alongside state; values are state-only and behavior-free.

Use `entity` when identity, ownership, lifecycle, or invariants matter. Use
`value` for concepts such as time windows, addresses, measurements, and other
descriptive data. The distinction affects equality, mutation, persistence, and
aggregate boundaries; it is not a claim about the eventual implementation
type.

```bo
interface ActivitySource do
  entity Organization do
    state :login :string
  end

  value TimeWindow do
    state :since :timestamp
    state :until :timestamp
  end

  behavior activity(organization Organization, window TimeWindow) returns Activity[]
end
```

Types are part of the interface that exposes them. Other interfaces reference
them with qualified names such as `ActivitySource.Organization`.

Large contracts can live in standalone `.bo` fragments and be imported by the
context that owns them:

```bo
# reporting.bo
context Reporting do
  import GitHubActivity from "contracts/github_activity.bo"
  import DailyReport from "contracts/daily_report.bo"

  exposes GitHubActivity
  exposes DailyReport
end
```

The name before `from` is the exact symbol being imported. A contract fragment
may define several interfaces, but each import selects one interface by name.
Architecture-level `.bo` and `.bom` imports use the same rule: the imported
name must match the architecture or map declared by the file.

```bo
# contracts/github_activity.bo
interface GitHubActivity do
  value TimeWindow do
    state :since :timestamp
    state :until :timestamp
  end

  behavior activities(organization Organization, window TimeWindow) returns ActivityFeed
end
```

Interface fragments may contain documentation, interfaces, their entities and
values, behaviors, and other relative fragment imports. Contexts, modules,
relationships, implementation metadata, and source maps remain in the main
architecture so its structural and data-flow view stays visible. Fragment
imports are also named and resolve only the requested interface.

Behaviors have explicit method names and may reference entities and values in
their language-neutral signatures:

```bo
interface ActivitySource do
  behavior activity(organization Organization, window TimeWindow) returns Activity[]
end
```

The architecture declares its implementation language and source root once.
Contexts and interfaces remain language-neutral, while module `file`
declarations provide the precise ownership of each source file:

```bo
architecture GitHubActivity do
  implementation crystal "./"
  entrypoint :main

  context Boundary do
    module Boundary do
      module CLI do
        uses Lib.ReportingApplication
      end
    end
  end

  context Infrastructure do
    module Infrastructure do
      module GitHub do
        implements GitHubActivity
      end
    end
  end

  context Lib do
    module Lib do
      module Activity do
        implements GitHubActivity
      end
      module Reporting do
        implements ReportingApplication
        uses GitHubActivity
        uses DailyReport
      end
    end
  end
end
```

Module names conventionally produce snake-case folders, so the example declares
`boundary/cli`, `infrastructure/github`, `lib/activity`, and
`lib/reporting` without embedding paths in the DSL. Those names are illustrative
architecture contexts; Bound's own Crystal source is organized by the capability
namespaces described above.
`implements` binds private code to a public contract, while `uses` permits a
dependency on an interface or another private module. Nested source folders
must have matching nested module declarations. The architecture-level
`entrypoint :main` derives the native entrypoint file from the target language and keeps the
executable outside the component module tree.

The example uses three explicit contexts as a screaming architecture:
`Boundary` contains replaceable user interfaces, `Infrastructure` contains
external-system adapters and parsing, and `Lib` contains the `Activity` and
`Reporting` bounded contexts plus their use-case orchestration.
The lib returns structured reporting data; Markdown rendering, stdout/file
output, and operational logging remain in the CLI boundary.

Architecture files can also enforce implementation quality limits. Limits are
disabled when omitted; each declared limit must be a positive integer:

```bo
quality do
  max_function_lines 15
  max_cyclomatic_complexity 10
  max_nesting_depth 4
  max_parameters 5
  max_file_lines 200
  rules do
    one_declaration_kind_per_file
  end
end
```

The implementation analyzer reports the source file and function when a mapped file exceeds
its file-length limit or a function exceeds its line, cyclomatic-complexity,
nesting-depth, or parameter limit. The declaration rule keeps top-level types,
functions, constants, and variables from being mixed in one source file.

## Compiler

The complete syntax and semantic rules are documented in the
[Bound language reference](docs/bound-language.md). Bound also includes a
stdio language server for live `.bo` diagnostics and completion in Zed; see the
[Zed setup guide](docs/zed.md). The planned vocabulary and
validation rules for asynchronous systems, queues, databases, events,
polymorphism, and external systems are documented in
[Architecture concepts](docs/architecture-concepts.md).

`bound compile` is the compiler entry point. It parses the architecture, resolves
relative imports, validates the architecture model, derives the implementation
source root, and runs the backend checks. Crystal checks source ownership,
conventional module paths, and file existence. Python, Ruby, and Go targets can
also be inspected as external source trees without adding those runtimes to
Bound itself.

```sh
# Scaffold a new architecture
bound init my-architecture

# Validate the model before implementation exists
bound check --design-only my-architecture/architecture.bo

# Format a specification and enforce formatting in CI
bound fmt -w my-architecture/architecture.bo
bound fmt --check my-architecture/architecture.bo

# Compile implementation-backed architecture and create a review
bound compile examples/aicop/aicop.bo > architecture.json
bound review examples/aicop/aicop.bo
```

`compile` prints the resolved compiler IR as JSON. `review` validates its Mermaid
diagrams, writes both HTML and Markdown reviews beside the specification, and opens
the standalone HTML page. The review contains the context, component, interaction,
contract/module, and source-ownership diagrams. The page uses Mermaid in the browser and
includes zoom and fullscreen controls. The render package also supports Markdown,
SVG, and HTML exports; HTML callers can point Mermaid at a local ESM asset or
embed a trusted UMD asset, and can opt into print-friendly CSS. The SVG export
is self-contained and selectable, preserving Mermaid source in metadata for
offline archival; browser-rendered SVG remains available through the HTML
review. The default `MermaidHTML` behavior remains CDN-backed for compatibility.

For evidence-led drivers, quality scenarios, and named architecture views, see
[Evidence-led architecture views](docs/architecture-views.md). The AICop example
is the checked-in reference for that approach.

The compiler reports failures by phase (`parse`, `validate`, or `analyze`) so a
future backend can add language-specific checks without coupling them to the
Bound parser. The architecture model is the compiler's intermediate
representation and is shared by validation, dependency analysis, and rendering
backends.

`bound check` is the CI-oriented validation command. Use `--design-only` for
architecture-first specifications whose implementation does not exist yet,
`--watch` for local feedback while editing, and `--json` for automation. JSON
failures contain stable diagnostic codes, phase, location, severity, message,
and suggestion fields; a successful check emits `{\"ok\":true}`.

Use `bound doctor [architecture.bo|directory]` to diagnose the architecture,
model, implementation root, and LSP setup. Add `--json` when consuming the
results from CI or editor tooling. `bound diff before.bo after.bo` compares two
language-level specifications without requiring either implementation tree and
reports context, module, and relationship changes.

Bound also exposes the compiler as a Crystal library for tools that do not want
to shell out to the CLI:

```crystal
program = Bound.compile("architecture.bo", Bound::Options.new)
puts program.to_json
```

The public module keeps the compiler implementation private. Diagnostic codes
use stable phase ranges (`BND100` resolve, `BND200` parse, `BND300` validate,
and `BND400` analyze); consumers should branch on `Code` rather than parsing
human-readable messages. Its `SchemaVersion` constant identifies the version emitted by `Program.JSON`.

Implementation validation uses language-specific analyzers behind the compiler.
Built-in Crystal, Go, Ruby, and Python analyzers are available; Go support is
only for inspecting external source trees and is not a Bound build dependency.

Within a schema version, existing IR fields retain their meaning and new fields
may be added. Consumers should ignore unknown JSON fields; breaking changes
increment the schema version.

## Automated architecture refresh

The `Refresh architecture with agent` workflow runs weekly or on demand. It
asks an agent to inspect source-backed `.bo`/`.bom` files, run the repository
checks, and open a pull request only when it finds evidence of drift. The agent
instructions live in [`.github/architecture-agent.md`](.github/architecture-agent.md).
Set the repository's `OPENAI_API_KEY` secret to enable the scheduled job. Every
change remains a normal pull request for human review; the workflow does not
merge or push directly to the default branch. Use the
[architecture PR review checklist](docs/architecture-review.md) when reviewing
those changes.

## Installation and builds

Bound requires Crystal 1.21 or newer. The compiler, CLI, renderer, and language
server are built from the Crystal shard in this repository.

Run the CLI from a repository checkout with the root launcher:

```sh
./bound init my-architecture
./bound check --design-only my-architecture/architecture.bo
./bound compile examples/aicop/aicop.bo
```

The launcher builds `src/bound/cli_main.cr` into `target/crystal/bound`. For a manually
placed standalone binary, build the command package directly:

```sh
crystal build --release -o target/crystal/bound src/bound/cli_main.cr
./target/crystal/bound compile examples/aicop/aicop.bo > architecture.json
```

Release archives are named `bound-<version>-<os>-<arch>`, where `<version>` is
the exact `vMAJOR.MINOR.PATCH` tag without the leading `v` in the filename. The
release also contains a SHA-256 checksum file and a
`bound-architecture-specs-<version>.tar.gz` archive containing the
source-controlled skill and its agent configuration. See
[`docs/releasing.md`](docs/releasing.md) for the versioning, changelog, and
compiler IR compatibility policy.

## Try it

The repository keeps production Crystal code under `src/`: the CLI entrypoint is
`src/bound/cli_main.cr`, and the compiler packages live alongside it.

Use the repository launcher from the checkout:

```sh
./bound compile examples/aicop/aicop.bo > architecture.json
./bound review examples/aicop/aicop.bo
```

The launcher builds a release binary at `target/crystal/bound` and reuses that
location on subsequent invocations. `crystal run src/bound/cli_main.cr` remains
available as a low-level fallback when the launcher is not suitable.

Run the test suite with:

```sh
crystal spec
```

The architecture model is intentionally independent of implementation
languages. Backends translate module and entrypoint names into their native
folder and executable conventions.

The Crystal implementation analyzer resolves the implementation locator relative
to the analyzed source root and checks ownership of mapped `.cr` files. Bound can
also inspect Python, Ruby, and Go source trees when those are the target of an
external architecture; the Bound compiler itself is Crystal-only.

For Ruby and Python, Bound deliberately stops at explicit source ownership and the
architecture's declared relationships. It does not infer a dependency graph
from `require`, Rails autoloading, or Bundler metadata: those mechanisms are
dynamic and would produce incomplete or environment-dependent results, while
current Ruby and Python architectures have not required implementation-level
dependency checking beyond ownership. If a real Ruby architecture needs a static
dependency backend, it should be added as a separate, evidence-driven feature
rather than silently changing the meaning of existing ownership checks.

## AICop architecture example

[`examples/aicop/aicop.bo`](examples/aicop/aicop.bo) documents the actual
Crystal codebase at `../aicop`. It models presentation, analysis orchestration,
projects/source discovery, languages, modules, metrics, thresholds, coverage,
plugins, and events. The companion `.bom` maps every checked-in Crystal source
file to its owning architecture module, so this example exercises both design
validation and implementation ownership analysis.

```sh
bound check examples/aicop/aicop.bo
bound compile examples/aicop/aicop.bo > aicop.json
bound review --no-open examples/aicop/aicop.bo
```

The review writes [`aicop.html`](examples/aicop/aicop.html) and
[`aicop.md`](examples/aicop/aicop.md) beside the specification by default.
