# Build an observed spec from code

Inspect the entry points, public interfaces, implementation modules, and calls across boundaries. Follow at least one real execution path. Derive the observed model independently of the intended spec.

Write a Bound architecture with contexts for actual responsibilities. Declare exposed contracts and dependencies supported by imports, calls, or dependency wiring. Include relative file paths and symbols in documentation blocks as evidence. Keep uncertain relationships explicit in prose. If the code violates a compiler rule, preserve the evidence and report the diagnostic.

Use the requested fresh output path and keep the intended spec intact. Run `bound check OUTPUT.bo` and correct transcription or syntax errors. Deliver the observed spec and any remaining architecture diagnostics. A separate agent can compare the two specs by responsibility, exposed contract, and dependency direction, tracing differences to the cited code.
