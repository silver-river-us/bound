# Bound language reference

This document is the canonical reference for the currently supported `.bo`
architecture language. Bound is line-oriented: whitespace around a statement is
ignored, statements do not use semicolons, and every block is closed with
`end`.

## Lexical rules

- Identifiers begin with `A-Z`, `a-z`, or `_`, followed by letters, digits, or
  `_`. Qualified names join identifiers with `.`.
- Types use an identifier or qualified name, optionally followed by `[]` for a
  list. Built-in contract types are `any`, `bool`, `decimal`, `float`, `int`,
  `string`, and `timestamp`.
- A `#` starts a comment and removes the remainder of that line.
- A documentation block is a pair of lines containing `"""`. Its contents are
  attached to the next architecture, context, interface, domain type,
  behavior, or relationship declaration.
- File paths and implementation locators are quoted strings. Import paths must
  be relative and must remain below the directory containing the importing
  file.

## Explaining modules

When writing or revising a Bound spec, review each module, including nested
modules. If its name and declarations leave its responsibility unclear, add
a short `#` comment immediately above the `module` line. Explain what the
module owns or where its responsibility ends. For example, a comment above
`module RetryPolicy do` could say `# Decides which failed deliveries can be retried.`
Skip the comment when it would only repeat the module name.

## Architecture grammar

The following is an intentionally compact EBNF summary. The semantic rules
below define constraints that cannot be expressed by the grammar alone.

```ebnf
architecture = "architecture" identifier "do",
               [ implementation ],
               { architecture-item },
               "end" ;

architecture-item = import | entrypoint | domain-type |
                    context | relationship ;

implementation = "implementation" identifier quoted-string ;
import = "import" identifier "from" quoted-string ;
entrypoint = "entrypoint" ":" identifier ;
relationship = identifier "->" identifier [ "via" identifier ] ;

context = "context" identifier "do",
          { context-item },
          "end" ;
context-item = import | "exposes" identifier | interface | module ;

interface = "interface" identifier "do",
            { interface-item },
            "end" ;
interface-item = domain-type | behavior ;

domain-type = ( "entity" | "value" ) identifier "do",
              { state | behavior },
              "end" ;
state = "state" ":" identifier ":" type ;
behavior = "behavior" identifier "(" [ parameters ] ")",
           [ "returns" type ] ;
parameters = parameter { "," parameter } ;
parameter = identifier type ;

a-module = "module" identifier "do",
           { module-item | a-module },
           "end" ;
module-item = "implements" qualified-name |
              "uses" qualified-name |
              "file" ":" identifier |
              "files" "[" [ file-atom { "," file-atom } ] "]" |
              "entrypoint" identifier [ quoted-string ] ;
file-atom = ":" identifier ;
```

The parser accepts `module` blocks only inside a context. The top-level
`entrypoint :name` form creates a root executable mapping; module entrypoints
may additionally provide an explicit source path.

## Imports

An import is resolved relative to the importing file:

```bo
import ReportingApplication from "contracts/reporting_application.bo"
import ExistingSources from "legacy/app.bom"
```

- `.bo` imports select a named architecture or contract fragment.
- `.bom` imports select a named source map for an existing repository.
- Import names must match the architecture, interface, or map declared by the
  imported file.
- Import cycles are rejected.
- A `.bo` fragment contributes the selected contract; contexts, modules,
  relationships, implementation metadata, and source mappings remain in the
  importing architecture.

## Semantic rules

- An implementation declaration supplies the language and root for source mappings. It is optional for a design without mappings.
- Names must be unique within their scope. This includes contexts, interfaces,
  domain types, behaviors, modules, states, and behavior parameters.
- `entity` represents an identity-bearing domain object and may declare
  behaviors. `value` represents descriptive data and cannot declare behaviors.
- Architecture-level domain types may be referenced by architecture behaviors.
  Contract types may reference primitives, types in the same interface, or
  exposed types in a related context using qualified names.
- A context can expose only interfaces declared in that context.
- `implements` must name an interface in the containing context. `uses` may name
  a local module, a parent/child module, a same-context module, a local
  interface, or an exposed interface in a related context.
- A relationship connects two different contexts. `via` must identify an
  interface exposed by the destination context, and that interface must be
  visible through the declared relationship.
- Module names are converted to conventional folder names. Sibling modules
  cannot collapse to the same folder name, and nested modules produce nested
  source paths.
- Every declared module file maps to one generated implementation source file.
  Paths are relative, normalized, and cannot escape the implementation root.
- Every module entrypoint must resolve to exactly one source mapping. The root
  entrypoint is derived from the implementation language unless explicitly
  mapped.
- Context dependencies must be acyclic. Every context in a multi-context spec must participate in a relationship.

## Source maps (`.bom`)

A source map describes an existing repository whose physical paths do not match
Bound's conventional module folders:

```bom
map ExistingSources do
  "app/services/reporting.rb" -> Lib.Reporting
  entrypoint main "bin/report" -> Boundary.CLI
end
```

The map name must match the symbol imported by the `.bo` file. Mapped paths are
relative to the implementation root, and each path may be mapped only once.

## Compilation

`bound check SPEC.bo` resolves imports and checks the model. `bound docs SPEC.bo` uses the same compiler and writes sibling Markdown and HTML files.
