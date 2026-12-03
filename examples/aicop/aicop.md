# Architecture: AICop

AICop is a deterministic, local static-analysis CLI.

The architecture is organized around capability boundaries rather than generic
services or models. A check flows from the presentation command through the
analysis application, project/source discovery, language and module detection,
metric calculation, threshold evaluation, coverage evidence, and declarative
plugins. TOML reporting and event publication are infrastructure-facing edges.

Primary architecture drivers:
- deterministic, local, CI-safe analysis
- extensible metrics and language detection without coupling domain rules to
parsers, filesystems, the CLI, or report formats
- safe declarative plugins with bounded execution
- reproducible TOML output and explicit threshold/coverage policy

Implementation: `crystal` at `../../../aicop/src`

## Context relationships

```mermaid
classDiagram
  class context_Analysis["Analysis"]
  class context_Coverage["Coverage"]
  class context_Events["Events"]
  class context_Languages["Languages"]
  class context_Metrics["Metrics"]
  class context_Modules["Modules"]
  class context_Plugins["Plugins"]
  class context_Presentation["Presentation"]
  class context_Projects["Projects"]
  class context_Thresholds["Thresholds"]
  context_Presentation --> context_Analysis : AnalyzeProject
  context_Presentation --> context_Coverage : CoverageEvaluation
  context_Presentation --> context_Thresholds : ThresholdPolicy
  context_Analysis --> context_Projects : ProjectSources
  context_Analysis --> context_Languages : LanguageDetection
  context_Analysis --> context_Modules : ModuleDetection
  context_Analysis --> context_Metrics : MetricCalculation
  context_Analysis --> context_Thresholds : ThresholdPolicy
  context_Analysis --> context_Plugins : MetricPlugin
  context_Analysis --> context_Events : Eventing
  context_Coverage --> context_Thresholds : ThresholdPolicy
  context_Coverage --> context_Projects : ProjectSources
```

## Component view

```mermaid
flowchart LR
  subgraph component_context_Analysis["Analysis"]
    component_Analysis["Analysis"]
    port_Analysis_AnalysisOutput(["AnalysisOutput"])
    component_Analysis -. exposes .-> port_Analysis_AnalysisOutput
    port_Analysis_AnalyzeProject(["AnalyzeProject"])
    component_Analysis -. exposes .-> port_Analysis_AnalyzeProject
    port_Analysis_FunctionAnalysisProvider(["FunctionAnalysisProvider"])
    component_Analysis -. exposes .-> port_Analysis_FunctionAnalysisProvider
  end
  subgraph component_context_Coverage["Coverage"]
    component_Coverage["Coverage"]
    port_Coverage_CoverageEvaluation(["CoverageEvaluation"])
    component_Coverage -. exposes .-> port_Coverage_CoverageEvaluation
  end
  subgraph component_context_Events["Events"]
    component_Events["Events"]
    port_Events_Eventing(["Eventing"])
    component_Events -. exposes .-> port_Events_Eventing
  end
  subgraph component_context_Languages["Languages"]
    component_Languages["Languages"]
    port_Languages_LanguageDetection(["LanguageDetection"])
    component_Languages -. exposes .-> port_Languages_LanguageDetection
  end
  subgraph component_context_Metrics["Metrics"]
    component_Metrics["Metrics"]
    port_Metrics_MetricCalculation(["MetricCalculation"])
    component_Metrics -. exposes .-> port_Metrics_MetricCalculation
  end
  subgraph component_context_Modules["Modules"]
    component_Modules["Modules"]
    port_Modules_ModuleDetection(["ModuleDetection"])
    component_Modules -. exposes .-> port_Modules_ModuleDetection
  end
  subgraph component_context_Plugins["Plugins"]
    component_Plugins["Plugins"]
    port_Plugins_MetricPlugin(["MetricPlugin"])
    component_Plugins -. exposes .-> port_Plugins_MetricPlugin
  end
  subgraph component_context_Presentation["Presentation"]
    component_Presentation["Presentation"]
    port_Presentation_CheckCLI(["CheckCLI"])
    component_Presentation -. exposes .-> port_Presentation_CheckCLI
  end
  subgraph component_context_Projects["Projects"]
    component_Projects["Projects"]
    port_Projects_ProjectSources(["ProjectSources"])
    component_Projects -. exposes .-> port_Projects_ProjectSources
  end
  subgraph component_context_Thresholds["Thresholds"]
    component_Thresholds["Thresholds"]
    port_Thresholds_ThresholdPolicy(["ThresholdPolicy"])
    component_Thresholds -. exposes .-> port_Thresholds_ThresholdPolicy
  end
  component_Presentation -->|"AnalyzeProject"| component_Analysis
  component_Presentation -->|"CoverageEvaluation"| component_Coverage
  component_Presentation -->|"ThresholdPolicy"| component_Thresholds
  component_Analysis -->|"ProjectSources"| component_Projects
  component_Analysis -->|"LanguageDetection"| component_Languages
  component_Analysis -->|"ModuleDetection"| component_Modules
  component_Analysis -->|"MetricCalculation"| component_Metrics
  component_Analysis -->|"ThresholdPolicy"| component_Thresholds
  component_Analysis -->|"MetricPlugin"| component_Plugins
  component_Analysis -->|"Eventing"| component_Events
  component_Coverage -->|"ThresholdPolicy"| component_Thresholds
  component_Coverage -->|"ProjectSources"| component_Projects
```

## Interaction view

```mermaid
sequenceDiagram
  participant participant_Analysis as Analysis
  participant participant_Coverage as Coverage
  participant participant_Events as Events
  participant participant_Languages as Languages
  participant participant_Metrics as Metrics
  participant participant_Modules as Modules
  participant participant_Plugins as Plugins
  participant participant_Presentation as Presentation
  participant participant_Projects as Projects
  participant participant_Thresholds as Thresholds
  participant_Presentation->>participant_Analysis: AnalyzeProject
  participant_Presentation->>participant_Coverage: CoverageEvaluation
  participant_Presentation->>participant_Thresholds: ThresholdPolicy
  participant_Analysis->>participant_Projects: ProjectSources
  participant_Analysis->>participant_Languages: LanguageDetection
  participant_Analysis->>participant_Modules: ModuleDetection
  participant_Analysis->>participant_Metrics: MetricCalculation
  participant_Analysis->>participant_Thresholds: ThresholdPolicy
  participant_Analysis->>participant_Plugins: MetricPlugin
  participant_Analysis->>participant_Events: Eventing
  participant_Coverage->>participant_Thresholds: ThresholdPolicy
  participant_Coverage->>participant_Projects: ProjectSources
```

## Contracts and modules

```mermaid
classDiagram
  class interface_Analysis_AnalysisOutput["AnalysisOutput"] {
    +write(project Project) : string
  }
  class interface_Analysis_AnalyzeProject["AnalyzeProject"] {
    +analyze(project Project) : MetricObservation[]
  }
  class interface_Analysis_FunctionAnalysisProvider["FunctionAnalysisProvider"] {
    +functions(source SourceFile) : string
  }
  class interface_Coverage_CoverageEvaluation["CoverageEvaluation"] {
    +evaluate(report CoverageReport) : ThresholdViolation[]
  }
  class interface_Events_Eventing["Eventing"] {
    +publish(project Project) : string
  }
  class interface_Languages_LanguageDetection["LanguageDetection"] {
    +detect(path string) : string
  }
  class interface_Metrics_MetricCalculation["MetricCalculation"] {
    +calculate(source SourceFile) : MetricObservation[]
  }
  class interface_Modules_ModuleDetection["ModuleDetection"] {
    +detect(path string) : string
  }
  class interface_Plugins_MetricPlugin["MetricPlugin"] {
    +run(source SourceFile) : MetricObservation[]
  }
  class interface_Presentation_CheckCLI["CheckCLI"] {
    +check(project string) : string
    +coverage(project string) : string
  }
  class interface_Projects_ProjectSources["ProjectSources"] {
    +read(source SourceFile) : string
    +source_files(project Project) : SourceFile[]
  }
  class interface_Thresholds_ThresholdPolicy["ThresholdPolicy"] {
    +evaluate(observation MetricObservation) : ThresholdViolation[]
  }
  class module_Analysis_Application["Analysis.Application"]
  module_Analysis_Application ..|> interface_Analysis_AnalyzeProject : implements
  module_Analysis_Application ..> interface_Events_Eventing : uses
  module_Analysis_Application ..> interface_Languages_LanguageDetection : uses
  module_Analysis_Application ..> interface_Metrics_MetricCalculation : uses
  module_Analysis_Application ..> interface_Modules_ModuleDetection : uses
  module_Analysis_Application ..> interface_Plugins_MetricPlugin : uses
  module_Analysis_Application ..> interface_Projects_ProjectSources : uses
  module_Analysis_Application ..> interface_Thresholds_ThresholdPolicy : uses
  class module_Analysis_Application_Dto["Analysis.Application.Dto"]
  class module_Analysis_Domain["Analysis.Domain"]
  module_Analysis_Domain ..|> interface_Analysis_FunctionAnalysisProvider : implements
  class module_Analysis_Infrastructure["Analysis.Infrastructure"]
  module_Analysis_Infrastructure ..|> interface_Analysis_AnalysisOutput : implements
  class module_Coverage_Application["Coverage.Application"]
  module_Coverage_Application ..|> interface_Coverage_CoverageEvaluation : implements
  module_Coverage_Application ..> interface_Projects_ProjectSources : uses
  module_Coverage_Application ..> interface_Thresholds_ThresholdPolicy : uses
  class module_Coverage_Domain["Coverage.Domain"]
  class module_Coverage_Infrastructure["Coverage.Infrastructure"]
  class module_Coverage_Infrastructure_TOML["Coverage.Infrastructure.TOML"]
  class module_Coverage_Presentation["Coverage.Presentation"]
  class module_Coverage_Presentation_CLI["Coverage.Presentation.CLI"]
  class module_Events_Application["Events.Application"]
  module_Events_Application ..|> interface_Events_Eventing : implements
  class module_Events_Domain["Events.Domain"]
  class module_Languages_Domain["Languages.Domain"]
  class module_Languages_Infrastructure["Languages.Infrastructure"]
  module_Languages_Infrastructure ..|> interface_Languages_LanguageDetection : implements
  class module_Metrics_Domain["Metrics.Domain"]
  module_Metrics_Domain ..|> interface_Metrics_MetricCalculation : implements
  class module_Metrics_Domain_Complexity["Metrics.Domain.Complexity"]
  class module_Metrics_Domain_Dependencies["Metrics.Domain.Dependencies"]
  class module_Metrics_Domain_Duplication["Metrics.Domain.Duplication"]
  class module_Metrics_Domain_Maintainability["Metrics.Domain.Maintainability"]
  class module_Metrics_Domain_Size["Metrics.Domain.Size"]
  class module_Metrics_Domain_Structure["Metrics.Domain.Structure"]
  class module_Metrics_Infrastructure["Metrics.Infrastructure"]
  class module_Metrics_Infrastructure_Complexity["Metrics.Infrastructure.Complexity"]
  class module_Modules_Domain["Modules.Domain"]
  class module_Modules_Infrastructure["Modules.Infrastructure"]
  module_Modules_Infrastructure ..|> interface_Modules_ModuleDetection : implements
  class module_Plugins_Domain["Plugins.Domain"]
  module_Plugins_Domain ..|> interface_Plugins_MetricPlugin : implements
  class module_Plugins_Infrastructure["Plugins.Infrastructure"]
  class module_Presentation_CLI["Presentation.CLI"]
  class module_Presentation_CLI_Check["Presentation.CLI.Check"]
  module_Presentation_CLI_Check ..|> interface_Presentation_CheckCLI : implements
  module_Presentation_CLI_Check ..> interface_Analysis_AnalyzeProject : uses
  module_Presentation_CLI_Check ..> interface_Coverage_CoverageEvaluation : uses
  module_Presentation_CLI_Check ..> interface_Thresholds_ThresholdPolicy : uses
  class module_Projects_Domain["Projects.Domain"]
  class module_Projects_Infrastructure["Projects.Infrastructure"]
  module_Projects_Infrastructure ..|> interface_Projects_ProjectSources : implements
  class module_Thresholds_Domain["Thresholds.Domain"]
  module_Thresholds_Domain ..|> interface_Thresholds_ThresholdPolicy : implements
  class module_Thresholds_Infrastructure["Thresholds.Infrastructure"]
```

## Domain model

```mermaid
classDiagram
  class object_CoverageReport["CoverageReport"] {
    +covered : decimal
    +format : string
  }
  class object_MetricObservation["MetricObservation"] {
    +metric : string
    +value : decimal
  }
  class object_Project["Project"] {
    +name : string
    +root : string
    +discover()
  }
  class object_SourceFile["SourceFile"] {
    +language : string
    +module : string
    +path : string
  }
  class object_ThresholdViolation["ThresholdViolation"] {
    +message : string
    +metric : string
  }
```

## Source ownership

```mermaid
flowchart TB
  classDef sourceModule fill:#f8fafc,stroke:#64748b,color:#0f172a
  subgraph source_module_root["AICop (root)"]
    source_root_count(["2 root files"]):::sourceModule
    %% file_aicop_cr aicop.cr belongs to Analysis.Application
    %% file_main_cr main.cr belongs to Presentation.CLI
  end
  subgraph source_context_Analysis["Analysis"]
    subgraph source_module_Analysis_Application["Analysis.Application"]
      source_count_Analysis_Application(["8 files"]):::sourceModule
      %% file_analysis_application_analysis_output_writer_cr analysis/application/analysis_output_writer.cr belongs to Analysis.Application
      %% file_analysis_application_analyze_project_cr analysis/application/analyze_project.cr belongs to Analysis.Application
      %% file_analysis_application_analyze_project_factory_cr analysis/application/analyze_project_factory.cr belongs to Analysis.Application
      %% file_analysis_application_analyze_project_handler_cr analysis/application/analyze_project_handler.cr belongs to Analysis.Application
      %% file_analysis_application_function_analysis_provider_cr analysis/application/function_analysis_provider.cr belongs to Analysis.Application
      %% file_analysis_application_plugin_violation_builder_cr analysis/application/plugin_violation_builder.cr belongs to Analysis.Application
      %% file_analysis_application_project_source_analysis_cr analysis/application/project_source_analysis.cr belongs to Analysis.Application
      %% file_analysis_application_source_excerpt_collector_cr analysis/application/source_excerpt_collector.cr belongs to Analysis.Application
    end
    subgraph source_module_Analysis_Application_Dto["Analysis.Application.Dto"]
      source_count_Analysis_Application_Dto(["3 files"]):::sourceModule
      %% file_analysis_application_dto_analysis_output_cr analysis/application/dto/analysis_output.cr belongs to Analysis.Application.Dto
      %% file_analysis_application_dto_analysis_output_analysis_cr analysis/application/dto/analysis_output_analysis.cr belongs to Analysis.Application.Dto
      %% file_analysis_application_dto_analysis_output_metrics_cr analysis/application/dto/analysis_output_metrics.cr belongs to Analysis.Application.Dto
    end
    subgraph source_module_Analysis_Domain["Analysis.Domain"]
      source_count_Analysis_Domain(["6 files"]):::sourceModule
      %% file_analysis_domain_analysis_cr analysis/domain/analysis.cr belongs to Analysis.Domain
      %% file_analysis_domain_file_analysis_cr analysis/domain/file_analysis.cr belongs to Analysis.Domain
      %% file_analysis_domain_function_analysis_cr analysis/domain/function_analysis.cr belongs to Analysis.Domain
      %% file_analysis_domain_module_analysis_cr analysis/domain/module_analysis.cr belongs to Analysis.Domain
      %% file_analysis_domain_project_analysis_cr analysis/domain/project_analysis.cr belongs to Analysis.Domain
      %% file_analysis_domain_source_excerpt_cr analysis/domain/source_excerpt.cr belongs to Analysis.Domain
    end
    subgraph source_module_Analysis_Infrastructure["Analysis.Infrastructure"]
      source_count_Analysis_Infrastructure(["9 files"]):::sourceModule
      %% file_analysis_infrastructure_toml_file_analysis_output_details_cr analysis/infrastructure/toml_file_analysis_output_details.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_quality_cr analysis/infrastructure/toml_file_analysis_output_quality.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_quality_details_cr analysis/infrastructure/toml_file_analysis_output_quality_details.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_quality_rankings_cr analysis/infrastructure/toml_file_analysis_output_quality_rankings.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_quality_review_cr analysis/infrastructure/toml_file_analysis_output_quality_review.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_quality_summary_cr analysis/infrastructure/toml_file_analysis_output_quality_summary.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_summary_cr analysis/infrastructure/toml_file_analysis_output_summary.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_toml_file_analysis_output_writer_cr analysis/infrastructure/toml_file_analysis_output_writer.cr belongs to Analysis.Infrastructure
      %% file_analysis_infrastructure_tree_sitter_function_analysis_provider_cr analysis/infrastructure/tree_sitter_function_analysis_provider.cr belongs to Analysis.Infrastructure
    end
  end
  subgraph source_context_Coverage["Coverage"]
    subgraph source_module_Coverage_Application["Coverage.Application"]
      source_count_Coverage_Application(["1 file"]):::sourceModule
      %% file_coverage_application_coverage_evaluator_cr coverage/application/coverage_evaluator.cr belongs to Coverage.Application
    end
    subgraph source_module_Coverage_Domain["Coverage.Domain"]
      source_count_Coverage_Domain(["4 files"]):::sourceModule
      %% file_coverage_domain_coverage_evaluation_cr coverage/domain/coverage_evaluation.cr belongs to Coverage.Domain
      %% file_coverage_domain_coverage_file_cr coverage/domain/coverage_file.cr belongs to Coverage.Domain
      %% file_coverage_domain_coverage_report_cr coverage/domain/coverage_report.cr belongs to Coverage.Domain
      %% file_coverage_domain_coverage_violation_cr coverage/domain/coverage_violation.cr belongs to Coverage.Domain
    end
    subgraph source_module_Coverage_Infrastructure["Coverage.Infrastructure"]
      source_count_Coverage_Infrastructure(["1 file"]):::sourceModule
      %% file_coverage_infrastructure_toml_coverage_report_loader_cr coverage/infrastructure/toml_coverage_report_loader.cr belongs to Coverage.Infrastructure
    end
    subgraph source_module_Coverage_Presentation_CLI["Coverage.Presentation.CLI"]
      source_count_Coverage_Presentation_CLI(["1 file"]):::sourceModule
      %% file_coverage_presentation_cli_coverage_command_cr coverage/presentation/cli/coverage_command.cr belongs to Coverage.Presentation.CLI
    end
  end
  subgraph source_context_Events["Events"]
    subgraph source_module_Events_Application["Events.Application"]
      source_count_Events_Application(["2 files"]):::sourceModule
      %% file_events_application_analysis_event_publisher_cr events/application/analysis_event_publisher.cr belongs to Events.Application
      %% file_events_application_event_source_cr events/application/event_source.cr belongs to Events.Application
    end
    subgraph source_module_Events_Domain["Events.Domain"]
      source_count_Events_Domain(["2 files"]):::sourceModule
      %% file_events_domain_analysis_events_cr events/domain/analysis_events.cr belongs to Events.Domain
      %% file_events_domain_event_cr events/domain/event.cr belongs to Events.Domain
    end
  end
  subgraph source_context_Languages["Languages"]
    subgraph source_module_Languages_Domain["Languages.Domain"]
      source_count_Languages_Domain(["2 files"]):::sourceModule
      %% file_languages_domain_language_cr languages/domain/language.cr belongs to Languages.Domain
      %% file_languages_domain_language_detector_cr languages/domain/language_detector.cr belongs to Languages.Domain
    end
    subgraph source_module_Languages_Infrastructure["Languages.Infrastructure"]
      source_count_Languages_Infrastructure(["1 file"]):::sourceModule
      %% file_languages_infrastructure_extension_language_detector_cr languages/infrastructure/extension_language_detector.cr belongs to Languages.Infrastructure
    end
  end
  subgraph source_context_Metrics["Metrics"]
    subgraph source_module_Metrics_Domain_Complexity["Metrics.Domain.Complexity"]
      source_count_Metrics_Domain_Complexity(["3 files"]):::sourceModule
      %% file_metrics_domain_complexity_cyclomatic_complexity_cr metrics/domain/complexity/cyclomatic_complexity.cr belongs to Metrics.Domain.Complexity
      %% file_metrics_domain_complexity_cyclomatic_complexity_braces_cr metrics/domain/complexity/cyclomatic_complexity_braces.cr belongs to Metrics.Domain.Complexity
      %% file_metrics_domain_complexity_nesting_cr metrics/domain/complexity/nesting.cr belongs to Metrics.Domain.Complexity
    end
    subgraph source_module_Metrics_Domain_Dependencies["Metrics.Domain.Dependencies"]
      source_count_Metrics_Domain_Dependencies(["5 files"]):::sourceModule
      %% file_metrics_domain_dependencies_blast_radius_cr metrics/domain/dependencies/blast_radius.cr belongs to Metrics.Domain.Dependencies
      %% file_metrics_domain_dependencies_dependencies_cr metrics/domain/dependencies/dependencies.cr belongs to Metrics.Domain.Dependencies
      %% file_metrics_domain_dependencies_dependency_graph_cr metrics/domain/dependencies/dependency_graph.cr belongs to Metrics.Domain.Dependencies
      %% file_metrics_domain_dependencies_direct_dependencies_cr metrics/domain/dependencies/direct_dependencies.cr belongs to Metrics.Domain.Dependencies
      %% file_metrics_domain_dependencies_direct_dependents_cr metrics/domain/dependencies/direct_dependents.cr belongs to Metrics.Domain.Dependencies
    end
    subgraph source_module_Metrics_Domain_Duplication["Metrics.Domain.Duplication"]
      source_count_Metrics_Domain_Duplication(["1 file"]):::sourceModule
      %% file_metrics_domain_duplication_duplicate_blocks_cr metrics/domain/duplication/duplicate_blocks.cr belongs to Metrics.Domain.Duplication
    end
    subgraph source_module_Metrics_Domain_Maintainability["Metrics.Domain.Maintainability"]
      source_count_Metrics_Domain_Maintainability(["1 file"]):::sourceModule
      %% file_metrics_domain_maintainability_readability_cr metrics/domain/maintainability/readability.cr belongs to Metrics.Domain.Maintainability
    end
    subgraph source_module_Metrics_Domain_Size["Metrics.Domain.Size"]
      source_count_Metrics_Domain_Size(["2 files"]):::sourceModule
      %% file_metrics_domain_size_line_length_cr metrics/domain/size/line_length.cr belongs to Metrics.Domain.Size
      %% file_metrics_domain_size_lines_of_code_cr metrics/domain/size/lines_of_code.cr belongs to Metrics.Domain.Size
    end
    subgraph source_module_Metrics_Domain_Structure["Metrics.Domain.Structure"]
      source_count_Metrics_Domain_Structure(["2 files"]):::sourceModule
      %% file_metrics_domain_structure_coupling_cr metrics/domain/structure/coupling.cr belongs to Metrics.Domain.Structure
      %% file_metrics_domain_structure_declaration_cohesion_cr metrics/domain/structure/declaration_cohesion.cr belongs to Metrics.Domain.Structure
    end
    subgraph source_module_Metrics_Infrastructure_Complexity["Metrics.Infrastructure.Complexity"]
      source_count_Metrics_Infrastructure_Complexity(["6 files"]):::sourceModule
      %% file_metrics_infrastructure_complexity_brace_nesting_plugin_cr metrics/infrastructure/complexity/brace_nesting_plugin.cr belongs to Metrics.Infrastructure.Complexity
      %% file_metrics_infrastructure_complexity_crystal_nesting_plugin_cr metrics/infrastructure/complexity/crystal_nesting_plugin.cr belongs to Metrics.Infrastructure.Complexity
      %% file_metrics_infrastructure_complexity_crystal_nesting_plugin_tokens_cr metrics/infrastructure/complexity/crystal_nesting_plugin_tokens.cr belongs to Metrics.Infrastructure.Complexity
      %% file_metrics_infrastructure_complexity_nesting_plugins_cr metrics/infrastructure/complexity/nesting_plugins.cr belongs to Metrics.Infrastructure.Complexity
      %% file_metrics_infrastructure_complexity_python_nesting_plugin_cr metrics/infrastructure/complexity/python_nesting_plugin.cr belongs to Metrics.Infrastructure.Complexity
      %% file_metrics_infrastructure_complexity_ruby_nesting_plugin_cr metrics/infrastructure/complexity/ruby_nesting_plugin.cr belongs to Metrics.Infrastructure.Complexity
    end
  end
  subgraph source_context_Modules["Modules"]
    subgraph source_module_Modules_Domain["Modules.Domain"]
      source_count_Modules_Domain(["2 files"]):::sourceModule
      %% file_modules_domain_module_detector_cr modules/domain/module_detector.cr belongs to Modules.Domain
      %% file_modules_domain_module_id_cr modules/domain/module_id.cr belongs to Modules.Domain
    end
    subgraph source_module_Modules_Infrastructure["Modules.Infrastructure"]
      source_count_Modules_Infrastructure(["1 file"]):::sourceModule
      %% file_modules_infrastructure_folder_structure_module_detector_cr modules/infrastructure/folder_structure_module_detector.cr belongs to Modules.Infrastructure
    end
  end
  subgraph source_context_Plugins["Plugins"]
    subgraph source_module_Plugins_Domain["Plugins.Domain"]
      source_count_Plugins_Domain(["1 file"]):::sourceModule
      %% file_plugins_domain_metric_plugin_cr plugins/domain/metric_plugin.cr belongs to Plugins.Domain
    end
    subgraph source_module_Plugins_Infrastructure["Plugins.Infrastructure"]
      source_count_Plugins_Infrastructure(["1 file"]):::sourceModule
      %% file_plugins_infrastructure_toml_declarative_metric_plugin_runner_cr plugins/infrastructure/toml_declarative_metric_plugin_runner.cr belongs to Plugins.Infrastructure
    end
  end
  subgraph source_context_Presentation["Presentation"]
    subgraph source_module_Presentation_CLI["Presentation.CLI"]
      source_count_Presentation_CLI(["2 files"]):::sourceModule
      %% file_presentation_cli_check_command_cr presentation/cli/check_command.cr belongs to Presentation.CLI
      %% file_presentation_cli_check_progress_subscriber_cr presentation/cli/check_progress_subscriber.cr belongs to Presentation.CLI
    end
  end
  subgraph source_context_Projects["Projects"]
    subgraph source_module_Projects_Domain["Projects.Domain"]
      source_count_Projects_Domain(["5 files"]):::sourceModule
      %% file_projects_domain_project_cr projects/domain/project.cr belongs to Projects.Domain
      %% file_projects_domain_project_repository_cr projects/domain/project_repository.cr belongs to Projects.Domain
      %% file_projects_domain_source_file_cr projects/domain/source_file.cr belongs to Projects.Domain
      %% file_projects_domain_source_path_cr projects/domain/source_path.cr belongs to Projects.Domain
      %% file_projects_domain_source_reader_cr projects/domain/source_reader.cr belongs to Projects.Domain
    end
    subgraph source_module_Projects_Infrastructure["Projects.Infrastructure"]
      source_count_Projects_Infrastructure(["2 files"]):::sourceModule
      %% file_projects_infrastructure_filesystem_project_repository_cr projects/infrastructure/filesystem_project_repository.cr belongs to Projects.Infrastructure
      %% file_projects_infrastructure_filesystem_source_reader_cr projects/infrastructure/filesystem_source_reader.cr belongs to Projects.Infrastructure
    end
  end
  subgraph source_context_Thresholds["Thresholds"]
    subgraph source_module_Thresholds_Domain["Thresholds.Domain"]
      source_count_Thresholds_Domain(["6 files"]):::sourceModule
      %% file_thresholds_domain_duplicate_settings_cr thresholds/domain/duplicate_settings.cr belongs to Thresholds.Domain
      %% file_thresholds_domain_project_configuration_cr thresholds/domain/project_configuration.cr belongs to Thresholds.Domain
      %% file_thresholds_domain_project_configuration_loader_cr thresholds/domain/project_configuration_loader.cr belongs to Thresholds.Domain
      %% file_thresholds_domain_threshold_evaluator_cr thresholds/domain/threshold_evaluator.cr belongs to Thresholds.Domain
      %% file_thresholds_domain_threshold_violation_cr thresholds/domain/threshold_violation.cr belongs to Thresholds.Domain
      %% file_thresholds_domain_thresholds_cr thresholds/domain/thresholds.cr belongs to Thresholds.Domain
    end
    subgraph source_module_Thresholds_Infrastructure["Thresholds.Infrastructure"]
      source_count_Thresholds_Infrastructure(["2 files"]):::sourceModule
      %% file_thresholds_infrastructure_toml_project_configuration_loader_cr thresholds/infrastructure/toml_project_configuration_loader.cr belongs to Thresholds.Infrastructure
      %% file_thresholds_infrastructure_toml_project_configuration_values_cr thresholds/infrastructure/toml_project_configuration_values.cr belongs to Thresholds.Infrastructure
    end
  end
```

### Mapped files

| Owner | Files |
| --- | --- |
| `Analysis.Application` | `aicop.cr`, `analysis/application/analysis_output_writer.cr`, `analysis/application/analyze_project.cr`, `analysis/application/analyze_project_factory.cr`, `analysis/application/analyze_project_handler.cr`, `analysis/application/function_analysis_provider.cr`, `analysis/application/plugin_violation_builder.cr`, `analysis/application/project_source_analysis.cr`, `analysis/application/source_excerpt_collector.cr` |
| `Analysis.Application.Dto` | `analysis/application/dto/analysis_output.cr`, `analysis/application/dto/analysis_output_analysis.cr`, `analysis/application/dto/analysis_output_metrics.cr` |
| `Analysis.Domain` | `analysis/domain/analysis.cr`, `analysis/domain/file_analysis.cr`, `analysis/domain/function_analysis.cr`, `analysis/domain/module_analysis.cr`, `analysis/domain/project_analysis.cr`, `analysis/domain/source_excerpt.cr` |
| `Analysis.Infrastructure` | `analysis/infrastructure/toml_file_analysis_output_details.cr`, `analysis/infrastructure/toml_file_analysis_output_quality.cr`, `analysis/infrastructure/toml_file_analysis_output_quality_details.cr`, `analysis/infrastructure/toml_file_analysis_output_quality_rankings.cr`, `analysis/infrastructure/toml_file_analysis_output_quality_review.cr`, `analysis/infrastructure/toml_file_analysis_output_quality_summary.cr`, `analysis/infrastructure/toml_file_analysis_output_summary.cr`, `analysis/infrastructure/toml_file_analysis_output_writer.cr`, `analysis/infrastructure/tree_sitter_function_analysis_provider.cr` |
| `Coverage.Application` | `coverage/application/coverage_evaluator.cr` |
| `Coverage.Domain` | `coverage/domain/coverage_evaluation.cr`, `coverage/domain/coverage_file.cr`, `coverage/domain/coverage_report.cr`, `coverage/domain/coverage_violation.cr` |
| `Coverage.Infrastructure` | `coverage/infrastructure/toml_coverage_report_loader.cr` |
| `Coverage.Presentation.CLI` | `coverage/presentation/cli/coverage_command.cr` |
| `Events.Application` | `events/application/analysis_event_publisher.cr`, `events/application/event_source.cr` |
| `Events.Domain` | `events/domain/analysis_events.cr`, `events/domain/event.cr` |
| `Languages.Domain` | `languages/domain/language.cr`, `languages/domain/language_detector.cr` |
| `Languages.Infrastructure` | `languages/infrastructure/extension_language_detector.cr` |
| `Metrics.Domain.Complexity` | `metrics/domain/complexity/cyclomatic_complexity.cr`, `metrics/domain/complexity/cyclomatic_complexity_braces.cr`, `metrics/domain/complexity/nesting.cr` |
| `Metrics.Domain.Dependencies` | `metrics/domain/dependencies/blast_radius.cr`, `metrics/domain/dependencies/dependencies.cr`, `metrics/domain/dependencies/dependency_graph.cr`, `metrics/domain/dependencies/direct_dependencies.cr`, `metrics/domain/dependencies/direct_dependents.cr` |
| `Metrics.Domain.Duplication` | `metrics/domain/duplication/duplicate_blocks.cr` |
| `Metrics.Domain.Maintainability` | `metrics/domain/maintainability/readability.cr` |
| `Metrics.Domain.Size` | `metrics/domain/size/line_length.cr`, `metrics/domain/size/lines_of_code.cr` |
| `Metrics.Domain.Structure` | `metrics/domain/structure/coupling.cr`, `metrics/domain/structure/declaration_cohesion.cr` |
| `Metrics.Infrastructure.Complexity` | `metrics/infrastructure/complexity/brace_nesting_plugin.cr`, `metrics/infrastructure/complexity/crystal_nesting_plugin.cr`, `metrics/infrastructure/complexity/crystal_nesting_plugin_tokens.cr`, `metrics/infrastructure/complexity/nesting_plugins.cr`, `metrics/infrastructure/complexity/python_nesting_plugin.cr`, `metrics/infrastructure/complexity/ruby_nesting_plugin.cr` |
| `Modules.Domain` | `modules/domain/module_detector.cr`, `modules/domain/module_id.cr` |
| `Modules.Infrastructure` | `modules/infrastructure/folder_structure_module_detector.cr` |
| `Plugins.Domain` | `plugins/domain/metric_plugin.cr` |
| `Plugins.Infrastructure` | `plugins/infrastructure/toml_declarative_metric_plugin_runner.cr` |
| `Presentation.CLI` | `main.cr`, `presentation/cli/check_command.cr`, `presentation/cli/check_progress_subscriber.cr` |
| `Projects.Domain` | `projects/domain/project.cr`, `projects/domain/project_repository.cr`, `projects/domain/source_file.cr`, `projects/domain/source_path.cr`, `projects/domain/source_reader.cr` |
| `Projects.Infrastructure` | `projects/infrastructure/filesystem_project_repository.cr`, `projects/infrastructure/filesystem_source_reader.cr` |
| `Thresholds.Domain` | `thresholds/domain/duplicate_settings.cr`, `thresholds/domain/project_configuration.cr`, `thresholds/domain/project_configuration_loader.cr`, `thresholds/domain/threshold_evaluator.cr`, `thresholds/domain/threshold_violation.cr`, `thresholds/domain/thresholds.cr` |
| `Thresholds.Infrastructure` | `thresholds/infrastructure/toml_project_configuration_loader.cr`, `thresholds/infrastructure/toml_project_configuration_values.cr` |
