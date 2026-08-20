# Bound repository architecture

Bound is implemented in Crystal. `src/bound.cr` is the public facade; its
namespaces scream the capabilities that make up the product. Technical concerns
such as parsing, validation, and serialization live inside the capability that
owns them instead of becoming top-level `boundary`, `lib`, or `infrastructure`
packages.

```text
Bound (facade)
├── Specification       .bo/.bom parsing, formatting, and architecture model
├── Compilation         program orchestration and implementation analysis
├── SourceAnalysis      ownership and quality checks for target source trees
├── ArchitectureViews   Mermaid, Markdown, HTML, and Structurizr output
├── Presentation         CLI commands and executable composition
└── Editor              stdio Language Server Protocol boundary
```

The Crystal files currently live beneath `src/bound/`, while their module
namespaces carry this capability structure (`Bound::Specification::Parser`,
`Bound::Compilation::Program`, `Bound::SourceAnalysis::Analyzer`, and so on).
The old root-level names (`Bound::Parser`, `Bound::Program`, `Bound::Analyzer`,
`Bound::Render`, and `Bound::LSP`) remain compatibility aliases for clients.

The model classes are also available under `Bound::Specification`, and
diagnostic types under `Bound::Diagnostics`. This keeps the public API cohesive
without forcing consumers to know how the source files are split internally.

The implementation analyzer can inspect Crystal, Python, Ruby, and Go source
trees as external targets. That target-language support does not make Go a
runtime or build dependency of Bound itself.

## Executables

The root launchers preserve the checkout workflow:

```sh
./bound ...
./bound-lsp ...
```

They build and cache release binaries in `target/crystal/` from
`src/bound/cli_main.cr` and `src/bound/lsp_server.cr`.

## Tests

Crystal specs live under `spec/` and are run with:

```sh
crystal spec
```

The source-backed AICop architecture remains under `examples/aicop/`; its
generated HTML and Markdown reviews are intentionally checked in alongside the
`.bo` and `.bom` sources.
