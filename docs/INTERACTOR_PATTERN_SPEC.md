# Interactor Pattern Specification

## Overview

This document defines the modularized interactor pattern used in this project. It surveys existing Ruby approaches, evaluates them against token-efficiency metrics (CL, CAF, CMD), and specifies the synthesized design that optimizes for AI-assisted development.

---

## Survey of Existing Patterns

### 1. collectiveidea/interactor gem

The most popular Ruby interactor library. Each interactor is a class with a `call` class method. Input and output flow through a mutable `context` hash.

```ruby
class PlaceOrder
  include Interactor

  def call
    order = Order.create(context.params)    # context keys discovered by reading body
    context.order = order
    context.fail!(message: "Invalid") unless order.valid?
  end
end

PlaceOrder.call(params: { item: "widget" })  # context is a hash — keys are implicit
```

**Characteristics:**
- Mutable shared context hash (keys are implicit, discovered only by reading implementation)
- `context.fail!` raises an exception internally for flow control
- Organizers compose multiple interactors, sharing the same context
- No type safety on inputs or outputs

### 2. dry-transaction / dry-monads

A railway-oriented approach using monadic Result types (`Success`/`Failure`). Steps are declared via DSL.

```ruby
class PlaceOrder
  include Dry::Transaction

  step :validate
  step :persist

  private

  def validate(input)
    if input[:quantity] > 0
      Success(input)
    else
      Failure(:invalid_quantity)
    end
  end

  def persist(input)
    Success(Order.create(input))
  end
end
```

**Characteristics:**
- Railway-oriented: each step returns `Success` or `Failure`, short-circuits on failure
- Depends on dry-monads, dry-auto_inject, dry-container ecosystem
- Rich monadic API (`bind`, `fmap`, `or`, `value_or`)
- Step DSL requires understanding the framework's wiring

### 3. Hanami 2 Slices

Hanami 2 uses "slices" as bounded contexts. Each slice has its own dependency container, auto-registration, and isolated namespace.

```ruby
# slices/ordering/actions/place_order.rb
module Ordering
  module Actions
    class PlaceOrder < Ordering::Action
      include Deps["repositories.order_repo"]

      def handle(request, response)
        order = order_repo.create(request.params[:order])
        response.body = order.to_json
      end
    end
  end
end
```

**Characteristics:**
- Slice = bounded context with isolated container
- Dependency injection via `Deps[]` mixin (dry-system)
- Auto-registration scans directories for classes
- Framework provides routing, actions, views, persistence layers
- Significant framework surface area

---

## Token-Efficiency Evaluation

### Evaluation Criteria

Each pattern is evaluated against the three project metrics:
- **CL (Context Load)**: How many characters must an agent read to understand and modify one use case?
- **CAF (Change Amplification Factor)**: How many files must change for a single logical modification?
- **CMD (Cross-Module Dependencies)**: How many cross-module constant references exist?

### Comparison Matrix

| Pattern | CL Impact | CAF Impact | CMD Impact |
|---------|-----------|------------|------------|
| **interactor gem** | Medium-High: must read implementation body to discover context keys; organizer chains require reading all participating interactors | Medium: context hash changes can ripple to all interactors in an organizer chain | Low-Medium: explicit constant references, but shared context creates implicit coupling |
| **dry-transaction** | High: must understand dry-monads API (~500 LOC), step DSL wiring, and container registration in addition to business logic | Low-Medium: steps are self-contained | Low: explicit step boundaries, but framework internals add hidden coupling |
| **Hanami 2 slices** | High: must understand slice container, auto-registration, Deps[] injection, and framework base classes (~thousands of LOC across dry-system ecosystem) | Medium: framework conventions may require changes to routes, actions, views for one feature | Low: slices enforce isolation, but Deps[] references create implicit cross-slice coupling |
| **Our synthesis** | **Low**: keyword args are self-documenting in signature; Result is ~35 LOC with zero deps; entire shared infrastructure is ~80 LOC | **Low**: changes stay within use case folder (1-3 files) | **Low**: direct constant references are visible, measurable by Prism AST |

### Key Findings

1. **Context hash vs. keyword arguments**: The interactor gem's context hash requires reading the entire method body to discover expected inputs. Keyword arguments make the contract visible in the method signature — an agent reads `def initialize(quantity:, customer_id:)` and immediately knows the inputs. This is a direct CL reduction.

2. **Framework dependency surface**: dry-transaction and Hanami add thousands of lines of framework code to the agent's potential context. Even if the agent doesn't read all framework source, it must understand framework concepts (monads, auto-injection, containers) to reason about the code. Our approach uses zero external dependencies — the entire shared infrastructure fits in ~80 lines.

3. **Implicit vs. explicit coupling**: DI containers (`Deps[]`) and context hashes create coupling that is invisible to static analysis. Direct class method calls (`UseCaseB::Interactor.call(...)`) produce constant references that Prism AST can detect — making CMD an honest metric.

---

## Synthesized Design

### Module Naming Convention

Use case module names are **verb-first** — they describe the action being performed, not the noun being acted upon.

```ruby
# Good — verb-first, reads as an imperative command
PlaceOrder::Interactor.call(...)
CheckCompatibility::Interactor.call(...)
AdviseWaterChange::Interactor.call(...)
LogReading::Interactor.call(...)

# Bad — noun-based, describes a thing rather than an action
OrderPlacer::Interactor.call(...)
CompatibilityCheck::Interactor.call(...)
WaterChangeAdvisor::Interactor.call(...)
ReadingLogger::Interactor.call(...)
```

**Why verb-first**: An interactor IS an action. The module name answers "what does this do?" not "what is this?". When an agent reads `AdviseWaterChange::Interactor.call(tank_id: 1)`, the intent is immediately clear — no need to open the file. This directly reduces CL by making cross-module call sites self-documenting.

**Folder names** follow the same convention in `snake_case`: `use_cases/place_order/`, `use_cases/check_compatibility/`, `use_cases/advise_water_change/`.

### Call Signature

```ruby
PlaceOrder::Interactor.call(items:, customer_id:) # => Result::Success or Result::Failure
```

- **Class method `.call`**: Single entry point. No need to instantiate manually.
- **Keyword arguments**: Self-documenting. The signature IS the input contract.
- **Returns `Result`**: Explicit success/failure. No exceptions for flow control.

### Result Object

```ruby
Result::Success.new(value: order)     # success? => true,  failure? => false, value => order
Result::Failure.new(error: domain_err) # success? => false, failure? => true,  error => domain_err
```

- Immutable (frozen after initialization)
- `value` is untyped — interactors decide what to return
- `error` must be a `DomainError` instance (enforced by `BaseInteractor#failure`)

**Why our own Result over dry-monads**: Our Result is ~35 lines, fully self-contained, zero dependencies. dry-monads is ~500+ LOC with a rich API (`bind`, `fmap`, `or`, `value_or`) that an agent must understand. For our use case, the simple two-class Result provides everything needed at a fraction of the CL cost.

### Why Class Inheritance Over Mixins

`class PlaceOrder::Interactor < Shared::BaseInteractor` is immediately discoverable — an agent sees the parent class and knows where to look for the contract. A mixin like `include Interactable` hides the contract behind module inclusion chains that must be traced.

---

## File Layout Convention

### Use Case Module

```
lib/token_optimal_code_patterns/use_cases/<name>/
  interactor.rb          # Public entry point — the ONLY file other modules call
  errors.rb              # Domain error classes for this use case (omit if none)
  internals/
    <poro>.rb            # Internal plain Ruby classes (domain objects, validators, etc.)
    <entity>_query.rb    # Use-case-specific reads (see Data Layer Convention)
    <entity>_operation.rb # Use-case-specific complex writes (see Data Layer Convention)
    <service>_gateway.rb # External API wrapper (see External Service Convention)
```

Each use case is a self-contained folder. The `interactor.rb` is the sole public interface — other modules never reach into a use case's internal files.

**`errors.rb` is optional.** Omit it entirely when a use case has no domain errors (e.g., a read-only use case where an empty result is valid). Do not create an empty placeholder — the missing file is self-documenting.

### Internal Classes Convention

Use cases often need supporting classes — domain objects, validators, mappers, query builders, etc. These are plain old Ruby objects (POROs) with no shared base class, organized under an `internals/` subdirectory.

**Rules:**
- Internal classes live in `internals/` and are namespaced under `<UseCaseName>::Internals`
- They must only be referenced within their own use case module — never by other modules
- No base class required — they are plain Ruby classes/structs
- Enforcement is by convention; the CMD metric (Prism AST) will detect violations

**Example:**

```ruby
# use_cases/place_order/internals/order.rb
module PlaceOrder
  module Internals
    class Order
      attr_reader :items, :total

      def initialize(items:)
        @items = items
        @total = items.sum(&:price)
      end
    end
  end
end
```

```ruby
# use_cases/place_order/interactor.rb
module PlaceOrder
  class Interactor < Shared::BaseInteractor
    def initialize(items:, customer_id:)
      @items = items
      @customer_id = customer_id
    end

    def call
      order = Internals::Order.new(items: @items)
      # ...
      success(value: order)
    end
  end
end
```

**Why `internals/` subdirectory over flat files**: The folder name is self-documenting — any agent (or developer) scanning the use case folder immediately sees the public surface (`interactor.rb`, `errors.rb`) separated from private implementation details (`internals/`). This visual separation reduces cognitive load without adding namespace complexity.

**Why `Internals` sub-module**: Mirrors the folder structure exactly. References like `Internals::Order` within the interactor make it explicit that this class is module-private. If an agent sees `PlaceOrder::Internals::Order` referenced from another module, the `Internals` namespace signals a convention violation — even before CMD measurement flags it.

### Shared Infrastructure

```
lib/token_optimal_code_patterns/shared/
  result.rb              # Result::Success / Result::Failure
  base_interactor.rb     # BaseInteractor with .call, success/failure helpers
  domain_error.rb        # Base class for all domain errors
  models/                # Canonical domain model value objects (see Domain Models)
  repositories/          # Base repos per entity (common CRUD)
  gateways/              # API clients (connection/auth config)
```

Shared infrastructure is minimal and rarely changes after initial setup. Repositories and gateways are added as entities and external services are introduced.

---

## Domain Models

Domain models are **immutable value objects** defined with Ruby's built-in `Data.define` (Ruby 3.2+). They replace raw SQLite hashes as the currency exchanged between repositories, internal classes, and interactors.

### Definition

Each model lives in `shared/models/<name>.rb` and defines its fields once as the canonical source of truth:

```ruby
# shared/models/book.rb
module Shared
  module Models
    Book = Data.define(
      :id, :title, :normalized_title, :author, :language,
      :genre, :published_year, :summary, :fetched_at, :created_at
    ) do
      def self.from_row(row)
        new(**members.to_h { |m| [m, row[m.to_s]] })
      end
    end
  end
end
```

**`from_row` factory**: converts a string-keyed SQLite row hash (sqlite3 v2 returns only string keys) into a typed model in one line. Unknown columns are silently dropped; missing columns produce `nil` values. Use the right factory for the right row shape.

**`#with` for state transitions**: since models are immutable, updates return a new instance: `book.with(fetched_at: now)`. This makes state changes explicit and visible at the call site — no silent mutation of a passed-in object.

### Projection Types

Use-case-specific projections (e.g., a book with its aggregated quote count) are also `Data.define` types living in `shared/models/`:

```ruby
# shared/models/book_listing.rb — must be required AFTER book.rb
BookListing = Data.define(*Book.members, :quote_count) do
  def self.from_row(row)
    new(**members.to_h { |m| [m, row[m.to_s]] })
  end
end
```

`*Book.members` splat means `BookListing` automatically picks up any new fields added to `Book` — no manual synchronization. Projection types are **flat** (not nested): `listing.title` rather than `listing.book.title`. Fewer hops = lower CL at call sites.

**Note on require order**: `book_listing.rb` must be required after `book.rb` because `*Book.members` is evaluated at class definition time. Document this in the top-level entry point's require sequence.

### Repositories as the Translation Boundary

Repositories are the one place where raw SQLite hashes become typed models. Everything above the repository layer speaks only in `Data` objects.

```ruby
def find(id)
  row = @db.execute("SELECT * FROM books WHERE id = ?", [id]).first
  row && Shared::Models::Book.from_row(row)   # boundary: hash → Data
end
```

**Exception — void save**: if a repo uses `INSERT OR IGNORE` (e.g., for deduplication), `last_insert_row_id` is unreliable on the ignored path. When no consumer needs the return value, the save method may return void. Document this explicitly when it occurs — it is an exception, not the norm.

AI/external API responses are not DB rows and stay as plain hashes until they cross the repo boundary.

### Why `Data.define` Over Other Options

| Option | CL cost | Mutability | Dependencies |
|--------|---------|-----------|--------------|
| **`Data.define`** | ~5 LOC per model, built-in | Immutable (frozen) | None — Ruby 3.2+ stdlib |
| `Struct` | ~5 LOC | Mutable by default | None |
| `Hash` | 0 LOC | Mutable | None — but no attribute contract |
| `Dry::Struct` | ~5 LOC + type DSL | Immutable | dry-struct ecosystem |

`Data.define` is the zero-dependency, zero-mutation choice. The immutability guarantee is important: a model passed across module boundaries cannot be silently mutated by its consumer — which would violate the "no cross-module internals" rule at runtime.

---

## Cross-Module Dependency Approach

**Decision**: Direct class method calls.

When a use case needs another use case, it calls the interactor directly:

```ruby
# Inside PlaceOrder::Interactor#call
result = ChargePayment::Interactor.call(amount: total, customer_id: @customer_id)
return result if result.failure?
```

### Trade-off Analysis

| Criterion | Direct Call | DI with Defaults |
|-----------|-----------|-----------------|
| **CL** | Lower — dependency visible at call site, no indirection | Higher — must read constructor to discover `@charge_payment` type, then trace |
| **CAF** | Same — if callee signature changes, caller updates (1 file) | Same |
| **CMD** | Honest — `ChargePayment::Interactor` constant reference visible to Prism AST | Same if default present; hidden if no default (coupling moves to caller's caller) |
| **Code size** | Fewer lines (~2-3 less per dependency) | More constructor boilerplate |
| **Testing** | `allow(ChargePayment::Interactor).to receive(:call)` | `Interactor.call(..., charge_payment: mock)` |

**Why direct calls win**: The dependency is self-documenting right at the call site. An agent reading the method body sees exactly what external modules are called and with what arguments. No indirection, no tracing through instance variables. CMD measurement via Prism AST is honest — coupling is visible, not hidden behind injection.

---

## Error Handling Strategy

### Two Error Categories

| Category | Mechanism | When |
|----------|-----------|------|
| **Unexpected errors** | Standard Ruby exceptions (`raise`/`rescue`) | Runtime failures, bugs, infrastructure issues (e.g., network timeout, nil reference) |
| **Domain errors** | Returned in `Result::Failure` | Known business rule violations (e.g., invalid quantity, insufficient funds) |

### Domain Error Design

```ruby
# shared/domain_error.rb
class Shared::DomainError
  attr_reader :message, :details
  # message: human-readable error description
  # details: optional hash for structured context (e.g., field-level validation errors)
end

# use_cases/place_order/errors.rb
module PlaceOrder
  class InvalidQuantity < Shared::DomainError; end
  class OutOfStock < Shared::DomainError; end
end
```

**Key rules:**
- `BaseInteractor#failure(error:)` enforces that `error` is a `DomainError` instance (raises `ArgumentError` otherwise)
- Each use case defines its own error subclasses in `errors.rb`
- Errors carry `message` (required) and `details` (optional hash)
- Cross-module callers can pattern-match on error class for specific handling

### Cross-Module Error Handling

```ruby
result = ChargePayment::Interactor.call(amount: total)
return result if result.failure?  # propagate failure as-is

# Or handle specific error types:
if result.failure? && result.error.is_a?(ChargePayment::InsufficientFunds)
  # specific handling
end
```

---

## Public API Specification

### BaseInteractor

| Method | Type | Description |
|--------|------|-------------|
| `.call(**kwargs)` | Class method | Instantiates with kwargs, calls `#call`, returns Result |
| `#call` | Instance method | Subclasses override. Must return Result. Raises `NotImplementedError` by default. |
| `#success(value:)` | Instance method (protected) | Returns `Result::Success.new(value: value)` |
| `#failure(error:)` | Instance method (protected) | Returns `Result::Failure.new(error: error)`. Raises `ArgumentError` if error is not a `DomainError`. |

### Result::Success

| Method | Returns | Description |
|--------|---------|-------------|
| `#success?` | `true` | Always true for Success |
| `#failure?` | `false` | Always false for Success |
| `#value` | Object | The success payload (untyped) |

### Result::Failure

| Method | Returns | Description |
|--------|---------|-------------|
| `#success?` | `false` | Always false for Failure |
| `#failure?` | `true` | Always true for Failure |
| `#error` | DomainError | The domain error object |

### DomainError

| Method | Returns | Description |
|--------|---------|-------------|
| `#message` | String | Human-readable error description |
| `#details` | Hash or nil | Optional structured context (e.g., `{ quantity: "must be positive" }`) |

---

## Data Layer Convention

Database access follows a CQRS-aligned three-tier naming convention that separates shared generic operations from use-case-specific reads and writes.

### Three-Tier Naming

| Filename | Purpose | Location | Read/Write |
|----------|---------|----------|------------|
| `shared/repositories/*_repository.rb` | Generic single-entity CRUD (save, find, delete) | Shared | Both (simple) |
| `internals/*_query.rb` | Use-case-specific reads (filtered searches, aggregations, joins) | Internal | Read |
| `internals/*_operation.rb` | Use-case-specific complex writes (multi-table, batch updates) | Internal | Write |

### Shared Repository (Generic CRUD)

Created when an entity first appears in the system. Provides common single-entity operations that are structurally identical across use cases.

```ruby
# shared/repositories/order_repository.rb
module Shared
  module Repositories
    class OrderRepository
      def save(order) = # insert or update single record
      def find(id) = # lookup by primary key
      def delete(id) = # remove single record
    end
  end
end
```

**Rules:**
- Only single-entity CRUD methods with trivial signatures belong here
- Never add use-case-specific queries or complex writes to shared repos
- Use cases that only need CRUD reference the shared repo directly (no subclass needed)
- Schema changes (column renames, migrations) are fixed in one place

### Internal Query (Use-Case-Specific Reads)

Custom read operations that are specific to one use case's needs. These could target read replicas in a production system with read-write segregation.

```ruby
# use_cases/list_orders/internals/order_query.rb
module ListOrders
  module Internals
    class OrderQuery
      def search(query:, status:, page:) = # filtered, paginated search
      def recent(limit:) = # latest N orders
      def revenue_by_month(year:) = # aggregation query
    end
  end
end
```

### Internal Operation (Use-Case-Specific Complex Writes)

Complex write operations that go beyond simple single-record CRUD — multi-table updates, batch processing, transactional writes spanning multiple entities.

```ruby
# use_cases/fulfill_order/internals/fulfillment_operation.rb
module FulfillOrder
  module Internals
    class FulfillmentOperation
      def call(order_id:, shipment:)
        # Multi-table: update order status + create shipment record + update inventory
      end
    end
  end
end
```

### Why This Split?

The naming convention is self-documenting and prevents a common anti-pattern: shared repositories that grow into god objects accumulating every query and write operation from every use case.

- See `*_repository.rb` in `shared/`? → Generic CRUD only. Do not add custom queries here.
- See `*_query.rb` in `internals/`? → Use-case-specific read. Belongs to this module only.
- See `*_operation.rb` in `internals/`? → Use-case-specific complex write. Belongs to this module only.

This convention is CQRS-aligned: reads (queries) and complex writes (operations) are explicitly separated by naming, which naturally supports read-write segregation at the infrastructure level if needed.

### Inheritance for Shared Repos

**Default: use `internals/*_query.rb` and `internals/*_operation.rb`, not subclassing.**

When a use case needs custom reads or writes, the first choice is always a standalone internal class with its own `db:` injection — not a subclass of the shared repository:

```ruby
# use_cases/list_books/internals/book_query.rb  ← standalone, not a subclass
module ListBooks
  module Internals
    class BookQuery
      def initialize(db: Shared::Database.connection)
        @db = db
      end

      def call(genre:, language:) = # filtered JOIN query — no CRUD surface needed
    end
  end
end
```

**Why standalone over subclass**: a use case that only needs one aggregation query has no reason to inherit `save`, `find`, and `delete`. Subclassing brings in the full CRUD surface — any future change to the shared repo's method signatures becomes this class's concern too. Standalone classes are narrower: they declare only what they actually need.

**When subclassing is appropriate**: only when the use case genuinely needs to *override or extend* the shared CRUD methods themselves — for example, to add soft-delete behaviour to `delete`, or to wrap `save` with domain-level validation that applies only in this context. The test: if you aren't overriding any parent methods, you probably don't need inheritance.

```ruby
# Example of a legitimate subclass — overriding delete to soft-delete
module ArchiveBook
  module Internals
    class BookRepository < Shared::Repositories::BookRepository
      def delete(id)
        @db.execute("UPDATE books SET archived_at = ? WHERE id = ?", [Time.now.utc.iso8601, id])
      end
    end
  end
end
```

The CMD metric (Prism AST) will record any subclass relationship as a cross-module dependency. If CMD is growing unexpectedly, check whether subclassing replaced a standalone query that didn't need inheritance.

---

## External Service Convention

External API access separates shared configuration from use-case-specific operations using composition (not inheritance).

### Shared API Client (Configuration Layer)

Handles connection, authentication, HTTP configuration, retries, and error mapping. This is truly shared — every call to the same external service needs the same auth and base URL.

```ruby
# shared/gateways/payment_client.rb
module Shared
  module Gateways
    class PaymentClient
      def initialize(api_key: ENV["PAYMENT_API_KEY"])
        @api_key = api_key
        @base_url = "https://api.payment.example.com"
      end

      def post(path, body:) = # authenticated POST with retries, error mapping
      def get(path, params: {}) = # authenticated GET
    end
  end
end
```

### Internal Gateway (Operation Layer)

Each use case wraps the specific API operation it needs, using the shared client. No inheritance — gateways compose with the client.

```ruby
# use_cases/place_order/internals/payment_gateway.rb
module PlaceOrder
  module Internals
    class PaymentGateway
      def initialize(client: Shared::Gateways::PaymentClient.new)
        @client = client
      end

      def charge(amount:, customer_id:)
        @client.post("/charges", body: { amount: amount, customer_id: customer_id })
      end
    end
  end
end
```

### Why Composition Over Inheritance?

Repositories and gateways have different sharing patterns:

| | What's shared | What's use-case-specific | Pattern |
|---|---|---|---|
| **Repository** | Operations (save, find, delete) | Specialized queries, complex writes | **Inheritance** |
| **Gateway** | Configuration (auth, base URL, retries) | API operations (endpoints, payloads) | **Composition** |

Repos share the operations themselves (save is identical across use cases). Gateways share the configuration layer (auth setup) but call entirely different endpoints — inheriting from a client that does `POST /charges` makes no sense when your use case needs `POST /refunds`.

### Gateway Responsibility Boundary

**Gateways handle transport. Interactors handle domain validation.**

An internal gateway returns `nil` only when the external service itself failed (network error, HTTP 4xx/5xx, unparseable response). It passes through the parsed response as-is — even if the response content is empty or incomplete.

The interactor is responsible for validating the response's domain meaning:

```ruby
# Internal gateway — transport concern only
def fetch(title:, count:)
  response = @client.complete(prompt: build_prompt(title:, count:))
  return nil unless response  # nil = transport failure

  response  # pass through even if quotes: [] — not the gateway's concern
end

# Interactor — domain validation
ai_response = Internals::QuoteFetchGateway.new.fetch(title: @title, count: @count)
return failure(error: AIServiceUnavailable.new("...")) unless ai_response       # transport failure
return failure(error: BookNotRecognized.new("...")) unless ai_response["quotes"]&.any?  # domain failure
```

**Why this boundary matters**: Conflating transport failure with domain validation forces the gateway to make business decisions (what counts as a valid response?) that belong to the interactor. It also prevents the interactor from distinguishing *why* the response was rejected — which is needed to return the correct domain error to the caller.

---

## Loading Strategy

**Manual `require_relative`** — no autoloader (Zeitwerk or otherwise).

Explicit requires serve as documentation: the require graph at the top of each file tells an agent exactly what dependencies exist. Zero external dependencies, zero magic.

```ruby
# lib/token_optimal_code_patterns.rb
require_relative "token_optimal_code_patterns/shared/result"
require_relative "token_optimal_code_patterns/shared/domain_error"
require_relative "token_optimal_code_patterns/shared/base_interactor"
```

**Future migration**: If the number of use cases and files grows significantly (e.g., 30+ files where maintaining require lists becomes tedious), we will switch to Zeitwerk autoloading. Zeitwerk is widely adopted by modern Ruby gems with large file counts (dry-rb, Grape, Hanami) and enforces the same file-naming conventions we already follow. The migration is straightforward — replace the require list with a 3-line Zeitwerk setup and add `zeitwerk` as a runtime dependency.

---

## Known Patterns & Gotchas

Non-obvious decisions and traps that have been discovered during implementation. New contributors (and new AI sessions) should read this section before modifying query or test code.

### GROUP_CONCAT + label filter: use a subquery, not a WHERE clause

When a query (a) JOINs the `labels` table to build a `GROUP_CONCAT(labels.name)` aggregate AND (b) needs to filter to only rows that have a specific label, use a **subquery** for the filter — not a `WHERE` on the outer JOIN.

```sql
-- Correct: subquery restricts which quotes to return; outer JOIN still sees all their labels
WHERE quotes.id IN (SELECT quote_id FROM labels WHERE name = ?)

-- Wrong: filtering on the outer JOIN restricts what GROUP_CONCAT sees
WHERE labels.name = ?
```

**Why it matters:** Filtering with `WHERE labels.name = ?` on the outer JOIN means `GROUP_CONCAT` only sees the matching label rows. A quote tagged `["resilience", "leadership"]` filtered by "resilience" would return `labels: ["resilience"]` instead of the full list — silently dropping data.

This pattern is applied in `ViewQuotes::Internals::QuoteQuery` and must be repeated in any future query that combines `GROUP_CONCAT(labels.name)` with label filtering: UC4 `SearchQuotes`, UC6 `PickDailyQuote`.

### Query result models: `labels` is `Array<String>`, not `Array<Label>`

`Shared::Models::QuoteWithLabels#labels` returns `Array<String>` (e.g. `["resilience", "cognition"]`), not `Array<Shared::Models::Label>`.

This is intentional. `QuoteQuery` and other read-side queries use `GROUP_CONCAT` to aggregate all label names into a single SQL column. `QuoteWithLabels.from_row` splits this string: `row["labels"].split(",")`. One row, no N+1 lookups.

The write-side (`LabelRepository#find_by_quote_id`) returns `Array<Label>` objects, but query models bypass repositories entirely — they are CQRS read models optimised for the read shape, not for symmetry with write-side objects.

**Practical rule:** In specs, assert `q.labels.include?("resilience")`, not `q.labels.map(&:name).include?(...)`. The same pattern applies to any future query model that aggregates labels via `GROUP_CONCAT`.

### Test seam: interactors instantiate internals directly (known limitation)

Interactors construct their internals with direct `Internals::X.new` calls inside `#call`. There is no built-in injection point. The current workaround in both unit and feature specs is a class-level stub:

```ruby
allow(Internals::QuoteFetchGateway).to receive(:new).and_return(gateway_with_stubbed_client)
```

This works but couples specs to the instantiation mechanism rather than the collaboration contract. A dedicated follow-up branch (`step-6h/interactor-seam`) will evaluate cleaner seam options (default-arg injection, a `Collaborators` value object, etc.).

**Until then:** follow the pattern established in `fetch_quotes/interactor_spec.rb` and `spec/features/support/feature_helper.rb`. For feature specs, only stub `QuoteFetchGateway` — `BookExistsQuery`, `FetchOperation`, and all read-side internals should run for real against the in-memory DB.

---

## Known Gaps — Future Considerations

The following scenarios are not yet covered by this spec. They will be addressed as they become relevant during implementation.

### Resolved — Local Implementation Decisions

The following were originally listed as high-priority gaps. On review, all three follow naturally from the existing pattern conventions and are best decided locally by implementers rather than prescribed at the pattern level.

**1. Cross-cutting concerns (logging, instrumentation, tracing)**
`.call` is already a template method — implementers override it or wrap it to add timing, logging, or tracing. No pattern-level hook DSL needed.

**2. Database transactions wrapping interactor logic**
Operations (`internals/*_operation.rb`) own complex writes by definition. Wrapping in `DB.transaction { ... }` is the obvious local choice within the operation. The interactor orchestrates; it does not manage transaction boundaries.

**3. Validation requiring database lookups**
Pure validations (format, presence) go inline in `#call`. DB-dependent validations (uniqueness, existence) can live in a dedicated `internals/*_validator.rb` or inline — implementers choose based on complexity. The `internals/` convention already provides the home for extracted validators.

### Medium Priority (needed as the application grows)

**4. Saga / compensation for cross-module failures**
When UseCaseA calls UseCaseB (which succeeds) and then a later step fails, the successful cross-module call may need to be rolled back (e.g., refund a charge). The spec covers early-return on failure but not compensating previously successful calls.

**5. Async / background job enqueuing**
Use cases that trigger background work (e.g., send confirmation email after order). Where does the job class live? Is async work its own use case module, or an internal detail? How does the interactor enqueue work?

**6. Event publishing / fan-out**
When one use case's success triggers multiple reactions across different modules (analytics, notifications, warehouse). Direct calls create tight coupling for fan-out scenarios. May need a lightweight pub/sub or event bus convention.

**7. Interactor composition / multi-step orchestration**
Complex use cases with 5+ sequential steps (validate → reserve → charge → create → notify). A single `#call` method becomes unwieldy. May need an organizer/pipeline pattern for step sequencing with early-exit on failure.

### Low Priority (can be handled with existing patterns)

**8. Pagination and metadata in Result**
Paginated results need records + metadata (total count, page, has_next?). Current Result's untyped `value` can hold a hash or struct, but the convention for pagination response shape is undocumented.

**9. File / blob storage access**
Uploading files or generating documents (S3, GCS). Not a traditional database or API. Likely fits the gateway pattern (shared client for storage config, internal gateway for specific operations) but is not explicitly documented.

**10. Feature flags / runtime configuration**
Use cases that behave differently based on feature flags or A/B tests. How to access flags — shared service, keyword arg, or environment? Cross-cuts multiple use cases without being a database or API concern.
