# Token-Optimal Code Patterns

## Purpose
A Ruby gem demonstrating that modularized interactor patterns are token-optimal for AI-assisted development — requiring fewer tokens to comprehend and modify, while maintaining high cohesion and low coupling.

## Current Status
- **Phase**: Step 0 — Project Scaffolding (complete)
- **Branch**: `main`
- **Next**: Step 1 — Research metrics design & measurement process

## Architecture Rules
- **Use case = module**: Each business use case gets its own folder under `lib/token_optimal_code_patterns/use_cases/`
- **Public Interactor**: The only entry point to a use case module. Other use cases call only public Interactors.
- **No cross-module internals**: Use case A never reaches into use case B's domain objects, validators, etc.
- **Result objects**: Interactors return Success/Failure, no exceptions for flow control.

## Key Metrics
- **CTR (Context Tokens Required)**: Tokens an AI must read to make a change. Lower = better.
- **CAF (Change Amplification Factor)**: Files touched per logical change. Lower = better.

## Project Structure
```
lib/token_optimal_code_patterns/
  use_cases/          # One folder per business use case (high cohesion)
  shared/             # Truly shared infrastructure (Result, base classes)
metrics/              # Measurement tooling (not part of gem)
spec/                 # Tests mirror lib/ structure
```

## Conventions
- Ruby 3.4.7 (via asdf, see .tool-versions)
- frozen_string_literal: true on all Ruby files
- RSpec for testing
- Git branch workflow: `step-N/short-description` branches, merge to `main`

## Key Files
- `TASKS.md` — Current task status and work tracker
- `metrics/MEASUREMENT_PROTOCOL.md` — (TBD) Metrics definitions and measurement process
- Memory files in `/Users/ming/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns/memory/`
