# Measurement Protocol

## Overview

This document defines the metrics and measurement process for evaluating the token efficiency of code design patterns. All metrics are **agent-agnostic** — they measure properties of the code itself, not of any specific AI model or tokenizer.

## Design Principle: Agent-Agnostic Metrics

Token counts vary 15-25% across AI providers (OpenAI tiktoken, Anthropic's tokenizer, Google SentencePiece). However, for source code, character count is roughly proportional to token count across all tokenizers. By measuring in universal units (characters, files), our metrics correlate with token cost for any model without depending on a specific provider.

---

## Primary Metrics

### CL — Context Load

**Question**: "How much must an agent read to make this change?"

- **Definition**: Total size (in characters) of all files in the context set required to understand and implement a change.
- **Unit**: Characters
- **Direction**: Lower is better
- **Why it matters**: Every character in the context set consumes input tokens. Patterns that localize knowledge (high cohesion) reduce CL by bounding the required reading to a small set of files.

### CAF — Change Amplification Factor

**Question**: "How many files must an agent modify?"

- **Definition**: Number of files modified per logical change unit.
- **Unit**: File count
- **Direction**: Lower is better (ideal: 1-2 files per change)
- **Why it matters**: Each file an agent must modify is also a file it must read and reason about. High CAF means scattered changes, which increases context requirements and error surface. Patterns with low coupling keep CAF low.

---

## Grounding Metric

### CMD — Cross-Module Dependencies

**Question**: "How coupled are the modules in this codebase?"

- **Definition**: Number of cross-module constant references per module, measured via AST analysis.
- **Unit**: Count of unique external module references
- **Direction**: Lower is better
- **Why it matters**: CMD is a structural predictor of CL and CAF. High CMD means a module depends on many others, which expands its context set (higher CL) and increases the chance that changes ripple across modules (higher CAF).
- **Measurement tool**: Ruby's built-in Prism parser (Ruby 3.3+). Scan for `ConstantReadNode` references that resolve to other modules. Zero external dependencies.

### Correlation Hypotheses

We track CMD alongside CL and CAF to validate these hypotheses over time:

| Hypothesis | Prediction |
|---|---|
| CMD predicts CL | Higher CMD → larger context set → higher CL |
| CMD predicts CAF | Higher CMD → more cross-module changes → higher CAF |
| Modularized interactor pattern keeps CMD low | Public Interactor as sole interface bounds CMD to 0-2 per module |

---

## Definitions

### Context Set (for CL)

The set of files an agent must read to successfully make a change. Inclusion rules:

| Include | Example |
|---|---|
| All files in the use case module being modified | `use_cases/place_order/*.rb` |
| Public interfaces of dependent modules (Interactor only) | `use_cases/charge_payment/interactor.rb` |
| Shared infrastructure files directly used | `shared/result.rb`, `shared/value_object.rb` |
| Test files for the module being modified | `spec/use_cases/place_order/*_spec.rb` |

| Exclude | Reason |
|---|---|
| Internal files of other modules | Encapsulated behind public Interactor |
| Transitive dependencies beyond public interfaces | Not needed for comprehension |
| Unrelated modules | Not referenced |
| Configuration, CI, tooling files | Not part of the change |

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

---

## Measurement Process

### Before a Change

1. **Define the change**: Write a one-sentence description of the behavior being added or modified.
2. **Identify the context set**: List every file an agent would need to read, applying the inclusion/exclusion rules above.
3. **Measure CL**: Sum the character count of all files in the context set.
   ```
   CL = sum(File.size(f) for f in context_set)
   ```
4. **Record** in `metrics/metrics_log.yml`.

### After a Change

5. **Count files modified**: Use `git diff --name-only` against the pre-change commit.
6. **Calculate CAF**: Files modified / change units (usually 1).
7. **Measure updated CL**: The context set may have grown (new files added). Record the new CL.
8. **Measure CMD**: Run the Prism-based coupling counter for the modified module(s).
9. **Record** all measurements in `metrics/metrics_log.yml`.

### Metrics Log Format

```yaml
# metrics/metrics_log.yml
---
- step: 5
  branch: step-5/first-use-case
  change_description: "Implement place_order use case with validation"
  change_units: 1
  before:
    context_set:
      - lib/token_optimal_code_patterns/shared/result.rb
      - lib/token_optimal_code_patterns/shared/value_object.rb
    cl_characters: 1200
  after:
    context_set:
      - lib/token_optimal_code_patterns/use_cases/place_order/interactor.rb
      - lib/token_optimal_code_patterns/use_cases/place_order/domain/order.rb
      - lib/token_optimal_code_patterns/shared/result.rb
      - spec/use_cases/place_order/interactor_spec.rb
    cl_characters: 3400
    files_modified:
      - lib/token_optimal_code_patterns/use_cases/place_order/interactor.rb
      - lib/token_optimal_code_patterns/use_cases/place_order/domain/order.rb
      - spec/use_cases/place_order/interactor_spec.rb
    caf: 3
    cmd:
      place_order: 1  # depends on shared/result
```

---

## Trend Analysis

After each step, evaluate:

1. **CL growth**: Does CL grow linearly (good — each new module adds a bounded amount) or super-linearly (bad — coupling is creeping in)?
2. **CAF stability**: Does CAF stay near 1-3 files (good) or increase with codebase size (bad)?
3. **CMD correlation**: Does CMD movement predict CL/CAF movement?

### Baseline Estimation (Conventional Patterns)

For theoretical comparison, estimate what CL and CAF would be under conventional patterns:

| Pattern | Expected CL Impact | Expected CAF Impact |
|---|---|---|
| Fat model (all logic on model class) | High — must read entire model + all touching services | High — model changes ripple to controllers, serializers, views |
| Service objects with exceptions | Medium-High — must read service + all models it touches + error handlers | Medium — service + caller + error handling sites |
| Modularized interactor (our approach) | Low — bounded to module folder + public interfaces of deps | Low — changes stay within module |

Estimate by sketching the conventional file structure for the same feature and counting characters.

---

## Tooling

| Metric | Tool | Implementation |
|---|---|---|
| CL | Character count | `File.size(path)` or `File.read(path).length` |
| CAF | Git diff | `git diff --name-only <before>..<after>` |
| CMD | Prism AST parser | Custom ~200-line Ruby script using `Prism.parse` + `ConstantReadNode` visitor |

All tooling lives in the `metrics/` directory and will be implemented in Step 4.

### CMD Implementation Notes (Prism API Spike)

Validated on Ruby 3.4.7 with Prism. The approach works as follows:

**Key AST nodes:**
- `Billing::ChargeCustomer` parses as a **`ConstantPathNode`** with `parent: ConstantReadNode(:Billing)` and `name: :ChargeCustomer`
- Deeply nested paths like `Notifications::SendEmail::Interactor` also resolve correctly — walk up `ConstantPathNode.parent` chain until reaching a `ConstantReadNode` to get the top-level module name

**Working visitor pattern:**

```ruby
require "prism"

class DependencyCollector < Prism::Visitor
  attr_reader :dependencies

  def initialize
    @dependencies = []
  end

  def visit_constant_path_node(node)
    root = node
    root = root.parent while root.parent.is_a?(Prism::ConstantPathNode)

    if root.parent.is_a?(Prism::ConstantReadNode)
      @dependencies << root.parent.name
    end

    super # continue visiting children
  end
end

tree = Prism.parse(source_code)
collector = DependencyCollector.new
tree.value.accept(collector)
collector.dependencies.uniq  # => [:Billing, :Shared, :Notifications]
```

**To compute CMD for a module**: parse all `.rb` files in the module folder, collect cross-module constant references, filter out references to the module's own namespace, count unique external modules referenced. Zero external dependencies — Prism is built into Ruby 3.3+.
