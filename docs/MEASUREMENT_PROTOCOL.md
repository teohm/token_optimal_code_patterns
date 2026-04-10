# Measurement Protocol

## Overview

This document defines the metrics and measurement process for evaluating the token efficiency of code design patterns. Measurements are **fully automated** — triggered by a post-merge git hook when feature branches are merged to main.

## Design Principle: Empirical Token Measurement

Instead of predicting what an agent would read (context set heuristics), we measure actual token consumption from Claude Code session data. This is the most honest and direct measure of token efficiency — no manual context set definitions, no human judgment required.

---

## Metrics Framework

### Primary Metric: Effective Input Tokens

**Question**: "How many tokens did the agent consume to make this change?"

- **Definition**: `input_tokens + cache_creation_input_tokens` across all Claude Code sessions that worked on a given branch.
- **Unit**: Token count
- **Direction**: Lower is better
- **Source**: Claude Code session JSONL files (`~/.claude/projects/<project>/*.jsonl`), fields `usage.input_tokens` and `usage.cache_creation_input_tokens`
- **Why not raw `input_tokens` alone**: Claude Code's prompt cache is highly effective — after the first turn, nearly all context is served from cache and registers as `cache_read_input_tokens`, not `input_tokens`. Raw `input_tokens` is consistently 5–74 tokens per session regardless of task size, making it useless as a signal. `cache_creation_input_tokens` captures tokens the model actually processed fresh this session (new files read, new conversation turns), which is the meaningful quantity.
- **Why not include `cache_read_input_tokens`**: Cached reads represent context from prior sessions, not this branch's work. Including them would conflate accumulated project history with the cost of the specific change.
- **Why it matters**: Effective input tokens directly measure what the agent had to process to complete a change. Patterns that localize knowledge (high cohesion) keep this number low by bounding what the agent needs to read. Observed range: ~1K tokens for minimal tooling changes, ~63K for cross-cutting retrofits.

### Supporting Metric: Output Tokens

- **Definition**: Total output tokens generated across all sessions on a branch.
- **Unit**: Token count
- **Direction**: Lower is better (for cost)
- **Source**: Same JSONL files

### Structural Metric: CAF — Change Amplification Factor

**Question**: "How many files must an agent modify?"

- **Definition**: Number of files modified per logical change unit.
- **Unit**: File count
- **Direction**: Lower is better (ideal: 1-3 files per change)
- **Source**: `git diff --name-only HEAD^1 HEAD` after merge
- **Why it matters**: Each modified file is also a file the agent must read and reason about. Patterns with low coupling keep CAF low.

### Structural Metric: CMD — Cross-Module Dependencies

**Question**: "How coupled are the modules in this codebase?"

- **Definition**: Number of cross-module constant references per module, measured via Prism AST analysis.
- **Unit**: Count of unique external module references per module
- **Direction**: Lower is better
- **Source**: Prism parser scanning `ConstantPathNode` references
- **Measurement**: Full snapshot of ALL modules on every measurement (not just modified modules)
- **Why it matters**: CMD is a structural predictor of token consumption. High CMD means a module depends on many others, expanding what the agent must read (more input tokens) and increasing the chance changes ripple (higher CAF).

### Trend Metric: Churn vs Complexity

**Question**: "Are files staying in the safe quadrant as the codebase grows?"

- **Definition**: Scatter plot of git commit frequency (churn) vs lines of code (complexity) per file.
- **Unit**: Quadrant classification per file: `safe`, `fine`, `tolerable`, `refactor`
- **Direction**: Zero files in `refactor` quadrant
- **Source**: `git log` for churn counts, LoC for complexity
- **Thresholds**: Median-based — files above median churn AND above median complexity are `refactor`
- **Scope**: Only `lib/**/*.rb` files
- **Full snapshot**: Measured across full project history on every measurement

### Correlation Hypotheses

| Hypothesis | Prediction |
|---|---|
| CMD predicts input tokens | Higher CMD → more files to read → more input tokens |
| CMD predicts CAF | Higher CMD → more cross-module changes → higher CAF |
| Interactor pattern keeps CMD low | Public Interactor as sole interface bounds CMD to 0-2 per module |
| Low CMD → stable churn | Decoupled modules don't churn when other modules change |
| No files reach `refactor` quadrant | Small, focused files = low complexity; low coupling = low churn |

---

## Definitions

### Logical Change Unit (for CAF)

One user-facing behavior modification. A single change unit represents one cohesive intent:

| Example | Change Units |
|---|---|
| Add a new validation rule to an existing use case | 1 |
| Add a new field to a domain object | 1 |
| Create an entirely new use case | 1 |
| Add a field + its validation + update tests (one user story) | 1 |
| Add a field in module A AND unrelated logic in module B | 2 |

### Module Boundary (for CMD)

A module is a top-level folder under `lib/token_optimal_code_patterns/use_cases/`. Each use case folder is one module. `shared/` is a separate module. A cross-module reference is any constant reference that resolves to a class or module defined in a different use case folder.

### Session-to-Branch Matching

- Claude Code session JSONL files contain a `gitBranch` field on each message
- Token counts are summed only from messages where `gitBranch` matches the merged branch name
- This filters out unrelated work done in the same session on other branches
- Multiple sessions on the same branch are aggregated (captures multi-day work)
- Known limitation: tokens spent on `main` before creating the branch are not counted

---

## Automation

### Trigger: Post-Merge Git Hook

Measurements are triggered automatically when a feature branch is merged to main via `git merge --no-ff`. The hook:

1. Parses the branch name and description from the merge commit message (convention: `Merge branch-name: description...`)
2. Exits silently if the message doesn't match (e.g., `git pull` merges)
3. Finds matching Claude Code sessions by `gitBranch` field
4. Runs all metrics: SessionAnalyzer, ChangeAmplification, CrossModuleDeps, ChurnComplexity
5. Appends a unified entry to `metrics/metrics_log.yml`
6. Auto-commits the log on main with message: `metrics: branch-name measurement`

### Installation

```sh
ruby metrics/bin/install_hook
```

### Manual Override

All metrics can be run individually:

```sh
ruby metrics/bin/analyze_session <branch_name>
ruby metrics/bin/measure_caf <before_ref> [after_ref]
ruby metrics/bin/measure_cmd [module_path]          # omit path for all modules
ruby metrics/bin/measure_churn_complexity [--since <window>]
ruby metrics/bin/record_measurement <branch_name> [before_ref] [description]
```

---

## Metrics Log Format

One file (`metrics/metrics_log.yml`), one entry per merge, all metrics together:

```yaml
- timestamp: "2026-04-15T10:30:00Z"
  branch: fetch-quotes
  change_description: "Implement FetchQuotes use case"
  change_units: 1
  sessions:
    - id: "abc-123"
    - id: "def-456"
  tokens:
    input: 45000
    output: 12000
    cache_read: 30000
    cache_creation: 8000
  files_read:
    - lib/token_optimal_code_patterns/shared/result.rb
    - lib/token_optimal_code_patterns/shared/base_interactor.rb
  files_modified:
    - lib/token_optimal_code_patterns/use_cases/fetch_quotes/interactor.rb
    - spec/use_cases/fetch_quotes/interactor_spec.rb
  caf: 2
  cmd:
    shared: 0
    fetch_quotes: 1
    save_quote: 1
  churn_complexity:
    summary:
      safe: 8
      fine: 0
      tolerable: 0
      refactor: 0
    files:
      - { file: shared/result.rb, churn: 1, loc: 18, quadrant: safe }
      - { file: use_cases/fetch_quotes/interactor.rb, churn: 1, loc: 35, quadrant: safe }
```

---

## Trend Analysis

After each merge, evaluate:

1. **Token stability**: Do input tokens stay flat as the codebase grows (good — each new module is self-contained) or grow super-linearly (bad — coupling is forcing the agent to read more)?
2. **CAF stability**: Does CAF stay near 1-3 files (good) or increase with codebase size (bad)?
3. **CMD correlation**: Does CMD movement predict token consumption movement?
4. **Churn/Complexity trend**: Are all files staying in the `safe` quadrant, or is anything drifting toward `refactor`?

### Baseline Estimation (Conventional Patterns)

For theoretical comparison, estimate what token consumption and CAF would be under conventional patterns:

| Pattern | Expected Token Impact | Expected CAF Impact |
|---|---|---|
| Fat model (all logic on model class) | High — must read entire model + all touching services | High — model changes ripple to controllers, serializers, views |
| Service objects with exceptions | Medium-High — must read service + all models it touches | Medium — service + caller + error handling sites |
| Modularized interactor (our approach) | Low — bounded to module folder + public interfaces of deps | Low — changes stay within module |

---

## Tooling

| Metric | Tool | Implementation |
|---|---|---|
| Input/Output tokens | Session JSONL parser | `Metrics::SessionAnalyzer` — parses `usage` fields from assistant messages |
| Files read | Session JSONL parser | `Metrics::SessionAnalyzer` — extracts `Read` tool_use file paths |
| CAF | Git diff | `Metrics::ChangeAmplification` — `git diff --name-only` |
| CMD | Prism AST parser | `Metrics::CrossModuleDeps` — `DependencyCollector < Prism::Visitor` |
| Churn vs Complexity | Git log + LoC | `Metrics::ChurnComplexity` — commit frequency + line count |

All tooling lives in `metrics/` (lib, bin, spec). No gem dependencies — Prism is built into Ruby 3.3+, JSON and YAML are stdlib.

### CMD Implementation Notes (Prism AST)

The `DependencyCollector` visitor walks `ConstantPathNode` chains to find top-level module references:

- `Shared::Result::Success` → detects `:Shared`
- `TokenOptimalCodePatterns::Shared::Result` → skips `TokenOptimalCodePatterns`, detects `:Shared`
- References to stdlib constants (`:File`, `:JSON`) are filtered out by checking against known module names
- Self-references are excluded (a module referencing its own namespace)
