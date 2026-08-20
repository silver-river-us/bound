# Evidence-led architecture views

Bound currently validates a canonical, implementation-aware architecture and
renders context, component, interaction, contract/module, domain, and source
ownership diagrams. Those diagrams answer useful static questions, but a large
system needs different views for different audiences and architecture drivers.

This document defines the next extension of Bound. It is a design proposal, not
yet `.bo` syntax or compiler behavior.

## Inspiration and principle

The Stitch Bank Vault design works as a model because it keeps a traceable
chain: drivers and quality scenarios → tactics and decisions → structural,
deployment, and runtime views. Adopt that chain without making code recovery
pretend it can know business intent.

Bound should retain one canonical architecture model and let named views project
the relevant slice. A view is not a second architecture file or a manually
duplicated diagram.

## Information model

Add four optional concepts alongside the existing architecture model:

| Concept | Purpose | Status values |
| --- | --- | --- |
| Driver | Functional requirement, quality attribute, constraint, or concern that shapes a decision | `observed`, `hypothesis`, `confirmed` |
| Scenario | Concrete stimulus, environment, response, and measurable expectation for a driver | `hypothesis`, `confirmed` |
| Tactic | Structural or operational response that supports a scenario, including trade-off | `observed`, `proposed`, `confirmed` |
| View | Named, question-led projection of architecture elements and supporting driver/tactic evidence | `current`, `target` |

Every recovered driver, scenario, and tactic needs an evidence reference and a
confidence level. A codebase agent may create hypotheses, but only confirmed
items can become enforceable policy.

## View catalogue

| View kind | Primary audience question | Projection |
| --- | --- | --- |
| `context` | What systems and ownership boundaries are involved? | Contexts, external systems, exposed contracts |
| `component` | How does one capability collaborate internally? | Focused modules, contracts, direct dependencies |
| `deployment` | Where do code, data, queues, and secrets run? | Workloads, infrastructure nodes, deployment relations |
| `interaction` | What happens on the important path and failure path? | Declared scenario steps across actors/components |
| `quality` | How does a design answer a quality scenario, and at what cost? | Driver, scenario, tactics, supporting components |
| `data` | Who owns data with important lifecycle, privacy, or consistency rules? | Types/stores, ownership, access boundaries |
| `source` | Which source files and imports realize a slice? | Existing file mappings and analyzer edges |

The current review should remain the all-up static overview. `bound review
--view <name>` should export only a named projection, while an unqualified
review writes the overview plus all declared views to HTML and Markdown.

## Illustrative future syntax

The exact grammar remains to be designed, but its shape should preserve a
single canonical architecture and explicit evidence:

```bound
driver PartnerResilience quality observed confidence :medium do
  evidence "jobs/submit_to_partner.rb:12-48"
end

scenario PartnerUnavailable for PartnerResilience hypothesis do
  stimulus "Partner API is unavailable during submission"
  response "Preserve the request, retry asynchronously, and notify the user"
  open_question "What retry budget and delivery guarantee are required?"
end

view SubmissionFlow interaction current do
  question "How is a partner submission isolated from the request path?"
  focus Applications.Submission
  include Boundary.API, Infrastructure.JobQueue, PartnerGateway
  supports PartnerResilience
end
```

This is deliberately separate from today's `quality` block, which enforces code
complexity limits. Quality scenarios describe architecture intent; quality
policies remain only for accepted, measurable enforcement rules.

## AICop initial views

For AICop, begin with these evidence-led views rather than trying to draw every
metric implementation at every level:

1. **System landscape** — presentation, analysis, project discovery, metrics,
   policy, coverage, plugins, and events.
2. **Check orchestration** — the path from `CheckCommand` through
   `AnalyzeProjectHandler` to source discovery, metric calculation, and output.
3. **Metric family view** — complexity, dependencies, duplication,
   maintainability, size, and structure with their parser-agnostic domain
   contracts.
4. **Policy and evidence view** — thresholds, coverage normalization, and
   declarative plugin boundaries.
5. **Source ownership** — the Crystal module/file mapping captured in
   `examples/aicop/aicop.bom`.

## Agent recovery contract

The `bound-architecture-specs` skill should produce two artifacts for an
existing system:

- A `.bo`/`.bom` specification containing observed architecture facts that
  Bound can validate.
- An architecture brief containing the evidence ledger, inferred and confirmed
  drivers, quality scenarios, tactics, selected views, trade-offs, and open
  questions.

The agent must cite repository-relative evidence, attach confidence to every
inference, and never silently turn an inferred priority into a hard rule or a
claim of compliance.

## Delivery sequence

1. Add driver/scenario/tactic/view types to Bound's IR and JSON output, with
   validation for identifiers, evidence, confidence, and references.
2. Add parser support and formatter coverage without changing existing `.bo`
   behavior.
3. Implement graph projection so every renderer consumes the same selected
   architecture slice.
4. Render component, interaction, source, and quality views first; add
   deployment once the language models infrastructure nodes explicitly.
5. Extend `bound review` to export named views by default and add AICop views
   from source evidence.
