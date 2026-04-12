# Token-Optimal Code Patterns

## Purpose
A Ruby gem demonstrating that modularized interactor patterns are token-optimal for AI-assisted development — requiring fewer tokens to comprehend and modify, while maintaining high cohesion and low coupling.

## Current Status
- **Phase**: Step 6 — Remaining use cases (UC6, UC5 up next)
- **Domain**: QuoteKeeper CLI — book quote extractor with AI gateway + SQLite cache
- **Metrics tooling**: Complete and automated via post-merge hook
- **UC1 FetchQuotes**: Complete (feature/fetch-quotes)
- **UC2 ListBooks**: Complete (feature/list-books)
- **UC3 ViewQuotes**: Complete (feature/view-quotes)
- **UC4 SearchQuotes**: Complete (feature/search-quotes) — cross-book keyword + label search, feed mode
- **Feature test suite**: Complete — 18 scenarios covering UC1/2/3/4 CLI examples and domain errors

## Key Metrics
- **Input Tokens**: Primary metric — actual tokens consumed from Claude Code session data. Lower = better.
- **CAF (Change Amplification Factor)**: Files modified per logical change. Lower = better.
- **CMD (Cross-Module Dependencies)**: Cross-module constant references via Prism AST. Full snapshot per measurement.
- **Churn vs Complexity**: Trend metric — files classified into quadrants (safe/fine/tolerable/refactor).
- See `docs/MEASUREMENT_PROTOCOL.md` for full definitions and automated measurement process.

## Architecture Rules
- **Use case = module**: Each business use case gets its own folder under `lib/token_optimal_code_patterns/use_cases/`
- **Public Interactor**: The only entry point to a use case module. Other use cases call only public Interactors.
- **No cross-module internals**: Use case A never reaches into use case B's domain objects, validators, etc.
- **Result objects**: Interactors return Success/Failure, no exceptions for flow control.

## Project Structure
```
lib/token_optimal_code_patterns/
  use_cases/          # One folder per business use case (high cohesion)
  shared/             # Truly shared infrastructure (Result, base classes)
docs/                 # Research and design documents
metrics/              # Measurement tooling and logs (not part of gem)
spec/                 # Tests mirror lib/ structure
```

## Project Process

### End-of-Session Retrospective
See `docs/RETROSPECTIVE_PROCESS.md` — run after every feature branch merge. Not optional.

### Continuous Refactoring
Small refactoring opportunities discovered during implementation belong in that branch — not deferred to a dedicated cleanup session. When planning a feature branch, explicitly look for refactoring tasks to absorb (extract shared helpers, improve naming, simplify test setup). This spreads the cost of improvement across all branches rather than letting it accumulate.

### Proactive Planning Checklist
When planning any new feature branch, explicitly address:
- **External dependencies**: Does this use case call an external service (AI, HTTP)? How will tests mock it?
- **Cross-module calls**: Which other use cases does this call? Are those the public Interactors only?
- **Cost implications**: Does the implementation incur real API costs? Default to free/local alternatives (Ollama over Anthropic).
- **Scope boundaries**: Is there a CLI layer, presentation concern, or delivery mechanism involved? If so, is it in scope?
- **Refactoring opportunities**: What shared patterns or boilerplate have accumulated that this branch can clean up?
- **Feature scenarios**: Does this UC have at least one happy-path and one error scenario in `spec/features/` matching the CLI examples in `docs/DOMAIN_DESIGN.md`?

### Feature Testing
Every UC branch includes `spec/features/` scenarios. See `docs/FEATURE_TESTING.md` for principles.

### Conventions
- Ruby 3.4.7 (via asdf, see .tool-versions)
- frozen_string_literal: true on all Ruby files
- RSpec for testing
- Git branch workflow: `feature/<name>` branches (e.g. `feature/pick-daily-quote`), merge to `main` with `--no-ff`
- Post-merge hook auto-records metrics and commits the log

### Weekly Housekeeping
Run weekly (or when starting a new session after a gap). Audit:
- MEMORY.md — remove broken refs, fix stale descriptions
- TASKS.md — archive completed items from "Up Next"
- CLAUDE.md — extract verbose sections to docs/, keep this file under ~80 lines
- Memory files — update stale content, merge duplicates
- docs/ — verify accuracy against current codebase

## Key Files
- `TASKS.md` — Current task status and work tracker
- `docs/MEASUREMENT_PROTOCOL.md` — Metrics definitions and automated measurement process
- `docs/INTERACTOR_PATTERN_SPEC.md` — Interactor pattern design and rationale
- `docs/DOMAIN_DESIGN.md` — QuoteKeeper domain design (6 use cases)
- `docs/RETROSPECTIVE_PROCESS.md` — End-of-session retrospective format and knowledge routing
- `docs/FEATURE_TESTING.md` — Feature test principles and conventions
- `metrics/` — Measurement tooling (lib, bin, spec) and metrics log
- Memory files in `/Users/ming/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns/memory/`
