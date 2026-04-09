# Tasks

## Current Phase: Step 4 — Metrics Tooling
Branch: `step-4/metrics-tooling` (not yet created)

### In Progress
_(none yet)_

### Up Next
- [ ] Build metrics tooling — CL counter, CAF from git, CMD via Prism (Step 4)
- [ ] Implement first use case module (Step 5)

### Completed
- [x] Initialize git repo and Ruby gem project structure (Step 0, branch: main)
- [x] Create CLAUDE.md, TASKS.md, memory files (Step 0, branch: main)
- [x] Research: Validate metrics — decided CL + CAF as primary, CMD as grounding (Step 1)
- [x] Research: Token counting approach — characters, agent-agnostic (Step 1)
- [x] Research: Define context set rules (Step 1)
- [x] Research: Define logical change unit for CAF (Step 1)
- [x] Research: Measurement protocol — step-by-step process (Step 1)
- [x] Research: Baseline estimation approach for conventional patterns (Step 1)
- [x] Research: Ruby coupling/cohesion tools — Flog not suitable, Prism-based CMD chosen (Step 1)
- [x] Deliverable: Write `metrics/MEASUREMENT_PROTOCOL.md` (Step 1, branch: step-1/metrics-research)
- [x] Reorganize: Move research docs from metrics/ to docs/ (Step 2, branch: step-2/interactor-research)
- [x] Research: Survey existing Ruby interactor patterns (interactor gem, dry-transaction, Hanami) (Step 2)
- [x] Research: Token-efficiency evaluation of each pattern on CL, CAF, CMD (Step 2)
- [x] Research: Synthesize pattern — keyword args, simple Result, direct calls, DomainError (Step 2)
- [x] Research: Cross-module dependency approach — direct calls over DI (Step 2)
- [x] Research: Error handling strategy — DomainError for domain, exceptions for unexpected (Step 2)
- [x] Deliverable: Write `docs/INTERACTOR_PATTERN_SPEC.md` (Step 2)
- [x] Skeleton: Result::Success / Result::Failure (Step 2)
- [x] Skeleton: DomainError base class (Step 2)
- [x] Skeleton: BaseInteractor with .call, success/failure helpers (Step 2)
- [x] Research: Internal classes convention — internals/ subdirectory with Internals namespace (Step 2)
- [x] Research: Data layer convention — CQRS-aligned three-tier naming: shared repos, internal queries, internal operations (Step 2)
- [x] Research: External service convention — shared API clients (composition), internal gateways (Step 2)
- [x] Research: Loading strategy — require_relative now, Zeitwerk when file count grows (Step 2)
- [x] Revisit: Cross-cutting concerns — resolved as local decision, .call is the natural hook (Step 2.5)
- [x] Revisit: Database transaction boundaries — resolved as local decision, operations own transactions (Step 2.5)
- [x] Revisit: Validation with DB lookups — resolved as local decision, inline or internals/ validator (Step 2.5)
- [x] Research: Interactor module naming convention — verb-first (Step 2, added to INTERACTOR_PATTERN_SPEC.md)
- [x] Research: Application domain choice — QuoteKeeper CLI book quote extractor (Step 3)
- [x] Deliverable: Write `docs/DOMAIN_DESIGN.md` — QuoteKeeper, 6 use cases, AI gateway, SQLite cache (Step 3)
