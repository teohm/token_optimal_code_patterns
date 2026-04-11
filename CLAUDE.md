# Token-Optimal Code Patterns

## Purpose
A Ruby gem demonstrating that modularized interactor patterns are token-optimal for AI-assisted development — requiring fewer tokens to comprehend and modify, while maintaining high cohesion and low coupling.

## Current Status
- **Phase**: Step 6 — Remaining use cases (up next)
- **Domain**: QuoteKeeper CLI — book quote extractor with AI gateway + SQLite cache
- **Metrics tooling**: Complete and automated via post-merge hook
- **UC1 FetchQuotes**: Complete (step-5a infra + step-5b use case)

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

Every use case branch must include a feature spec in `spec/features/<use_case>_spec.rb`. This is part of the branch's definition of done — not an optional add-on.

**Purpose**: `spec/features/` is the automated proof that the architecture's core claim holds — every CLI usage example in `docs/DOMAIN_DESIGN.md` is reachable purely through public Interactors with no access to use-case internals.

**What to cover**: One scenario per CLI example in `docs/DOMAIN_DESIGN.md` for the UC, plus one scenario per named domain error. Check the UC's section in the doc — the CLI examples and error list are the checklist.

**How to write a feature spec**:

1. Require only the public interactor — never anything under `internals/`:
   ```ruby
   require "token_optimal_code_patterns/use_cases/fetch_quotes/interactor"
   # NOT: require ".../internals/quote_fetch_gateway"
   ```

2. Add a leading comment to each `it` block with the literal CLI command it represents:
   ```ruby
   # quote fetch "Thinking, Fast and Slow" --count 7
   it "fetches and caches quotes for an English book" do ...
   ```

3. Use the helpers from `spec/features/support/feature_helper.rb` (auto-loaded):
   - `stub_ai_client_response(hash)` — stubs only `AiClient#complete`; the gateway itself runs for real
   - `default_ai_response(title:, count:, language:)` — sensible base response to override
   - `seed_book(title:, genre:, language:)` — insert a book directly via repo (for read-UC setup)
   - `seed_quote(book_id:, rank:, labels:)` — insert a quote directly via repo

4. Assert return-value **content**, not just status. `expect(result).to be_success` alone is a smoke test, not a feature test:
   ```ruby
   expect(result.value[:quote_count]).to eq(7)       # good
   expect(result.value.map(&:rank)).to eq([1, 2])    # good
   expect(result).to be_success                       # not enough on its own
   ```

5. Seed strategy — pick the one that matches what's actually under test:
   - **Direct repo seeding** (`seed_book`, `seed_quote`) for read UCs (ViewQuotes, ListBooks, SearchQuotes, PickDailyQuote) — the fetch path is irrelevant to what's under test
   - **Public interactor round-trip** for scenarios that prove interactor-level behaviour (e.g. `BookAlreadyFetched` — call FetchQuotes twice; seeding via repo would bypass the check)

**Architectural guard** — run before merging:
```bash
grep -r "internals" spec/features/   # must return zero matches
```

**What is and isn't stubbed**: Only `AiClient#complete` is stubbed. Everything else — internals, repositories, SQLite transactions — runs for real against an in-memory DB. This is what makes these feature tests, not unit tests.

### Conventions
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
