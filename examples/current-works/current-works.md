# Architecture: CurrentWorks

Current-state, system-level architecture recovered from the CurrentWorks
monorepo.

CurrentWorks is a polyglot product suite: a FastAPI gateway, two FastAPI
applications, a Laravel application, and a Python gRPC scraping service. This
is deliberately a design-only specification: the products have separate
implementation roots and languages, so a single Bound implementation target
cannot honestly own or statically validate their source files. It documents
the observed runtime contracts between deployable applications instead.

Source revision: f911699181b6b945884c8c83dfa7d8127c93eaf4
Inspected: 2026-08-14

Implementation: `python` at `../../../current_works`

## Context relationships

```mermaid
classDiagram
  class context_Gateway["Gateway"]
  <<context>> context_Gateway
  class context_Innovation["Innovation"]
  <<context>> context_Innovation
  class context_Operations["Operations"]
  <<context>> context_Operations
  class context_Pulse["Pulse"]
  <<context>> context_Pulse
  class context_Scraping["Scraping"]
  <<context>> context_Scraping
  context_Gateway --> context_Pulse : via IdentityDirectory
  context_Operations --> context_Gateway : via Session
  context_Operations --> context_Scraping : via PageExtraction
  context_Innovation --> context_Gateway : via Session
```

## Component view

```mermaid
flowchart LR
  subgraph component_context_Gateway["Gateway"]
    component_Gateway["Gateway"]
    port_Gateway_Session(["Session"])
    component_Gateway -. exposes .-> port_Gateway_Session
  end
  subgraph component_context_Innovation["Innovation"]
    component_Innovation["Innovation"]
    port_Innovation_EnergyKnowledgeGraph(["EnergyKnowledgeGraph"])
    component_Innovation -. exposes .-> port_Innovation_EnergyKnowledgeGraph
  end
  subgraph component_context_Operations["Operations"]
    component_Operations["Operations"]
    port_Operations_OperationalWorkspace(["OperationalWorkspace"])
    component_Operations -. exposes .-> port_Operations_OperationalWorkspace
  end
  subgraph component_context_Pulse["Pulse"]
    component_Pulse["Pulse"]
    port_Pulse_EnergyInsights(["EnergyInsights"])
    component_Pulse -. exposes .-> port_Pulse_EnergyInsights
    port_Pulse_IdentityDirectory(["IdentityDirectory"])
    component_Pulse -. exposes .-> port_Pulse_IdentityDirectory
  end
  subgraph component_context_Scraping["Scraping"]
    component_Scraping["Scraping"]
    port_Scraping_PageExtraction(["PageExtraction"])
    component_Scraping -. exposes .-> port_Scraping_PageExtraction
  end
  component_Gateway -->|"via IdentityDirectory"| component_Pulse
  component_Operations -->|"via Session"| component_Gateway
  component_Operations -->|"via PageExtraction"| component_Scraping
  component_Innovation -->|"via Session"| component_Gateway
```

## Interaction view (declared relationships)

```mermaid
sequenceDiagram
  participant participant_Gateway as Gateway
  participant participant_Innovation as Innovation
  participant participant_Operations as Operations
  participant participant_Pulse as Pulse
  participant participant_Scraping as Scraping
  participant_Gateway->>participant_Pulse: via IdentityDirectory
  participant_Operations->>participant_Gateway: via Session
  participant_Operations->>participant_Scraping: via PageExtraction
  participant_Innovation->>participant_Gateway: via Session
```

## Contracts and modules

```mermaid
classDiagram
  class context_Gateway["Gateway"]
  <<context>> context_Gateway
  class interface_Gateway_Session["Session"]
  <<interface>> interface_Gateway_Session
  context_Gateway o-- interface_Gateway_Session : owns
  interface_Gateway_Session : +issue(grant AccessGrant) returns string
  interface_Gateway_Session : +validate(token string, app string) returns AccessGrant
  class module_Gateway["Gateway"]
  <<module>> module_Gateway
  context_Gateway o-- module_Gateway : owns
  class context_Innovation["Innovation"]
  <<context>> context_Innovation
  class interface_Innovation_EnergyKnowledgeGraph["EnergyKnowledgeGraph"]
  <<interface>> interface_Innovation_EnergyKnowledgeGraph
  context_Innovation o-- interface_Innovation_EnergyKnowledgeGraph : owns
  interface_Innovation_EnergyKnowledgeGraph : +explore(region string, kinds string[]) returns Entry[]
  interface_Innovation_EnergyKnowledgeGraph : +relate(entry_id string, related_entry_id string) returns Entry
  class module_Innovation["Innovation"]
  <<module>> module_Innovation
  context_Innovation o-- module_Innovation : owns
  class context_Operations["Operations"]
  <<context>> context_Operations
  class interface_Operations_OperationalWorkspace["OperationalWorkspace"]
  <<interface>> interface_Operations_OperationalWorkspace
  context_Operations o-- interface_Operations_OperationalWorkspace : owns
  interface_Operations_OperationalWorkspace : +automate(workflow string, parameters any) returns string
  interface_Operations_OperationalWorkspace : +manage(resource string, command string, payload any) returns any
  class module_Operations["Operations"]
  <<module>> module_Operations
  context_Operations o-- module_Operations : owns
  class context_Pulse["Pulse"]
  <<context>> context_Pulse
  class interface_Pulse_EnergyInsights["EnergyInsights"]
  <<interface>> interface_Pulse_EnergyInsights
  context_Pulse o-- interface_Pulse_EnergyInsights : owns
  interface_Pulse_EnergyInsights : +query(query EnergyQuery) returns any
  interface_Pulse_EnergyInsights : +run_pipeline(name string, parameters any) returns string
  class interface_Pulse_IdentityDirectory["IdentityDirectory"]
  <<interface>> interface_Pulse_IdentityDirectory
  context_Pulse o-- interface_Pulse_IdentityDirectory : owns
  interface_Pulse_IdentityDirectory : +activate(clerk_user_id string, email string, clerk_org_id string, organization_name string) returns ProvisionedIdentity
  interface_Pulse_IdentityDirectory : +billing_account(tenant_id string, clerk_org_id string, clerk_user_id string) returns BillingAccount
  interface_Pulse_IdentityDirectory : +resolve(clerk_user_id string, email string, clerk_org_id string) returns ProvisionedIdentity
  interface_Pulse_IdentityDirectory : +store_billing_customer(tenant_id string, clerk_org_id string, clerk_user_id string, stripe_customer_id string) returns BillingAccount
  class module_Pulse["Pulse"]
  <<module>> module_Pulse
  context_Pulse o-- module_Pulse : owns
  class module_Pulse_Energy["Pulse.Energy"]
  <<module>> module_Pulse_Energy
  context_Pulse o-- module_Pulse_Energy : owns
  class module_Pulse_Identity["Pulse.Identity"]
  <<module>> module_Pulse_Identity
  context_Pulse o-- module_Pulse_Identity : owns
  class context_Scraping["Scraping"]
  <<context>> context_Scraping
  class interface_Scraping_PageExtraction["PageExtraction"]
  <<interface>> interface_Scraping_PageExtraction
  context_Scraping o-- interface_Scraping_PageExtraction : owns
  interface_Scraping_PageExtraction : +scrape(request ScrapeRequest) returns Page
  interface_Scraping_PageExtraction : +select_css(request ScrapeRequest) returns string[]
  interface_Scraping_PageExtraction : +select_xpath(request ScrapeRequest) returns string[]
  class module_Scraping["Scraping"]
  <<module>> module_Scraping
  context_Scraping o-- module_Scraping : owns
  module_Gateway ..|> interface_Gateway_Session : implements
  module_Innovation ..|> interface_Innovation_EnergyKnowledgeGraph : implements
  module_Operations ..|> interface_Operations_OperationalWorkspace : implements
  module_Pulse_Energy ..|> interface_Pulse_EnergyInsights : implements
  module_Pulse_Identity ..|> interface_Pulse_IdentityDirectory : implements
  module_Scraping ..|> interface_Scraping_PageExtraction : implements
```

## Domain model

```mermaid
classDiagram
  class object_Tenant["Tenant"]
  <<entity>> object_Tenant
  object_Tenant : +id string
  object_Tenant : +name string
  object_Tenant : +slug string
  class object_User["User"]
  <<entity>> object_User
  object_User : +clerk_user_id string
  object_User : +email string
  object_User : +id string
```

## Source ownership

```mermaid
flowchart TB
  source_none["No source mappings declared"]
```
