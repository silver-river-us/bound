# Bound repository architecture

Bound is implemented in Crystal. The architecture language, compiler, format
checker, renderers, CLI, and editor server are all under `src/bound`.

```text
src/bound.cr             language-neutral model and validation
src/bound/parser.cr      .bo and .bom parsing
src/bound/compiler.cr    compiler orchestration and IR
src/bound/analyzer.cr    implementation ownership checks
src/bound/render.cr      Mermaid, Markdown, HTML, and Structurizr output
src/bound/cli.cr         command-line boundary
src/bound/lsp.cr         stdio Language Server Protocol boundary
```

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
`src/bound/cli.cr` and `src/bound/lsp_server.cr`.

## Tests

Crystal specs live under `spec/` and are run with:

```sh
crystal spec
```

The source-backed AICop architecture remains under `examples/aicop/`; its
generated HTML and Markdown reviews are intentionally checked in alongside the
`.bo` and `.bom` sources.
