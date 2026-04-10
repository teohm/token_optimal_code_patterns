# Token-Optimal Code Patterns

## Purpose
A Ruby gem demonstrating that modularized interactor patterns are token-optimal for AI-assisted development — requiring fewer tokens to comprehend and modify, while maintaining high cohesion and low coupling.

## Current Status
- **Phase**: Step 5 — First use case implementation (up next)
- **Domain**: QuoteKeeper CLI — book quote extractor with AI gateway + SQLite cache
- **Metrics tooling**: Complete and automated via post-merge hook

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

## Conventions
- Ruby 3.4.7 (via asdf, see .tool-versions)
- frozen_string_literal: true on all Ruby files
- RSpec for testing
- Git branch workflow: feature branches, merge to `main` with `--no-ff`
- Post-merge hook auto-records metrics and commits the log

## Key Files
- `TASKS.md` — Current task status and work tracker
- `docs/MEASUREMENT_PROTOCOL.md` — Metrics definitions and automated measurement process
- `docs/INTERACTOR_PATTERN_SPEC.md` — Interactor pattern design and rationale
- `docs/DOMAIN_DESIGN.md` — QuoteKeeper domain design (6 use cases)
- `metrics/` — Measurement tooling (lib, bin, spec) and metrics log
- Memory files in `/Users/ming/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns/memory/`
