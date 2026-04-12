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

After each use case implementation (or major step), Claude leads a retrospective before the session ends. The purpose is to distill lessons learned while context is still fresh — preventing knowledge loss when the session is cleared.

**When to run**: After every feature branch is merged to `main`. Do not skip even if the implementation went smoothly — smooth sessions have lessons too.

**Format** (Claude leads, user responds):
1. **What went well** — patterns confirmed, decisions validated, implementation that was smooth
2. **What went wrong** — boundary violations, test failures, incorrect assumptions, anything that required backtracking
3. **What to improve** — process gaps, missing conventions, refactoring opportunities spotted
4. **Lessons to capture** — anything non-obvious that a future team member (or Claude in a new session) would benefit from knowing

**Output — always update before closing the session**:
- `CLAUDE.md` — if a process or convention changed
- `docs/INTERACTOR_PATTERN_SPEC.md` — if a pattern boundary was clarified or violated
- Memory files — decisions, feedback, project state that should persist across Claude sessions
- `TASKS.md` — any refactoring opportunities to absorb into the next branch

**Knowledge routing — memory vs. repo**: Memory files are Claude-only and invisible to the rest of the team. After updating memory, explicitly ask: *does this lesson belong in the repo too?* Route to the right level:

| Lesson type | Natural home |
|---|---|
| Code quirk or non-obvious type | Inline comment at the source |
| Pattern decision with rationale | `docs/INTERACTOR_PATTERN_SPEC.md` |
| Tech debt or open issue | `TASKS.md` |
| Process change | `CLAUDE.md` |

If a lesson is only saved to memory, the team never sees it. The repo is the source of truth.

The retrospective is not optional. It is how this project compounds knowledge over time.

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

Every UC branch includes a `spec/features/<use_case>_spec.rb` as part of its definition of done.

**Why**: This is the automated proof that the architecture's core claim holds — every CLI usage example in `docs/DOMAIN_DESIGN.md` is reachable purely through public Interactors with no access to internals.

**Principles**:
- Cover every CLI example and named error in the UC's `DOMAIN_DESIGN.md` section
- Public interactors only — `grep -r "internals" spec/features/` must return zero matches
- Assert return-value content, not just success/failure status
- Each scenario carries a leading comment with the literal CLI command it represents
- Only `AiClient#complete` is stubbed; everything else runs for real

See `spec/features/support/feature_helper.rb` and existing specs for helpers and examples.

### Conventions
- Ruby 3.4.7 (via asdf, see .tool-versions)
- frozen_string_literal: true on all Ruby files
- RSpec for testing
- Git branch workflow: `feature/<name>` branches (e.g. `feature/pick-daily-quote`), merge to `main` with `--no-ff`
- Post-merge hook auto-records metrics and commits the log

## Key Files
- `TASKS.md` — Current task status and work tracker
- `docs/MEASUREMENT_PROTOCOL.md` — Metrics definitions and automated measurement process
- `docs/INTERACTOR_PATTERN_SPEC.md` — Interactor pattern design and rationale
- `docs/DOMAIN_DESIGN.md` — QuoteKeeper domain design (6 use cases)
- `metrics/` — Measurement tooling (lib, bin, spec) and metrics log
- Memory files in `/Users/ming/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns/memory/`
