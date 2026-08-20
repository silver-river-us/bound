# Evidence-led recovery and architecture views

Use this reference for an existing codebase. It prevents a recovered architecture
from presenting implementation clues as settled product intent.

## Evidence ledger

Record each conclusion in a compact table before writing the specification:

| Conclusion | Classification | Confidence | Evidence | Follow-up |
| --- | --- | --- | --- | --- |
| Partner submission is retried asynchronously | observed | high | `jobs/submit.rb`, `config/sidekiq.yml` | Confirm delivery guarantee and retry budget |
| Availability during partner outage is prioritized | hypothesis | medium | async retry path, timeout handling | Confirm SLO and user-notification behavior |

Use `observed` only for facts directly represented in source, configuration,
tests, or supplied documents. Use `hypothesis` for a likely driver inferred from
multiple facts. Use `confirmed` only when a user, requirement, ADR, or other
authoritative artifact states it explicitly.

## Recover drivers before structures

Search for these evidence classes:

1. Constraints: hosting, mandated vendors, regulatory obligations, supported
   runtimes, or team/time boundaries.
2. Functional drivers: entrypoints, primary workflows, public APIs, queues,
   scheduled work, and integration seams.
3. Quality evidence: authorization, encryption, audit records, tenant filters,
   timeouts, retries, idempotency, rate limits, caching, telemetry, and tests.
4. Trade-offs: comments, ADRs, configuration choices, or deliberately avoided
   dependencies that explain what was optimized and what was accepted.

Do not infer a numeric SLO, compliance certification, or data guarantee solely
from a library name. State the missing proof as an open question.

## Produce views that answer one question

| View | Question | Required evidence |
| --- | --- | --- |
| Context | Who owns each capability and which external systems matter? | Entrypoints, public boundaries, integrations |
| Component | Which modules collaborate inside a focused capability? | Imports, interfaces, service boundaries |
| Deployment | Where do workloads, data, secrets, and queues run? | IaC, manifests, compose files, cloud configuration |
| Interaction | How does one significant scenario proceed and fail? | Controllers, jobs, API clients, state transitions, tests |
| Quality | Which tactics support a driver and what trade-off do they introduce? | Code/config/test evidence and explicit requirements |
| Data/ownership | Who owns sensitive or lifecycle-critical data? | Schemas, migrations, models, access controls |

Avoid a generic "everything" diagram. Name the audience and question in each
view's title. A view may include a focused slice plus the contracts, data stores,
or external systems needed to explain it.

## Deliverable for an existing system

Write a Bound `.bo`/`.bom` pair for checked architecture facts. Add a companion
Markdown brief with:

1. Scope and revision inspected.
2. Evidence ledger.
3. Ranked drivers and quality scenarios, separated into confirmed and inferred.
4. Architecture decisions/tactics, each linked to evidence and a trade-off.
5. Focused views selected from the catalogue above.
6. Open questions and the observation needed to answer each one.

Only promote confirmed drivers into an enforceable `quality` block. Keep
recovered hypotheses in the companion brief until a human accepts them.
