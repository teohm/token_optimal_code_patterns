# Domain Design: QuoteKeeper

## Overview

QuoteKeeper is a CLI tool that extracts the most popular quotes from any book using an AI model with web search, caches them locally with contextual explanations, and provides search and export capabilities. It supports books in any language (English, Chinese, etc.).

The core value proposition: look up a book once, pay the AI token cost once, then refer back to those quotes forever from a local cache.

---

## Data Models (SQLite)

### `books`

| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | |
| title | TEXT NOT NULL | Original title as provided by user |
| normalized_title | TEXT NOT NULL UNIQUE | Lowercase, stripped punctuation, collapsed whitespace — used for dedup and lookup |
| author | TEXT | Extracted by LLM |
| language | TEXT | "en", "zh", etc. — detected or specified |
| genre | TEXT | Extracted by LLM (e.g. "philosophy", "fiction", "business") |
| published_year | INTEGER | Extracted by LLM |
| summary | TEXT | One-paragraph book summary from LLM |
| fetched_at | TEXT NOT NULL | ISO 8601 — when quotes were last fetched |
| created_at | TEXT NOT NULL | ISO 8601 |

**Title normalization**: The `normalized_title` column enables forgiving lookups without fuzzy matching. A shared utility function (`Shared::TitleNormalizer`) applies: lowercase → strip punctuation → collapse whitespace. For example, `"Thinking, Fast and Slow"` and `"thinking fast and slow"` both normalize to `"thinking fast and slow"`. The original `title` is preserved for display. All lookups (FetchQuotes duplicate check, ViewQuotes, RefreshQuotes, SearchQuotes) match against `normalized_title`. ISBN was considered but rejected — ISBN identifies a specific edition/format, not the work itself, and users naturally think in titles not ISBN numbers.

### `quotes`

| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | |
| book_id | INTEGER FK | |
| text | TEXT NOT NULL | The quote itself |
| context | TEXT NOT NULL | Explanation of what the author meant — prevents misinterpretation |
| chapter | TEXT | Which chapter/section, if identifiable |
| page_number | INTEGER | If available |
| rank | INTEGER NOT NULL | Popularity/relevance rank (1 = most popular) |
| created_at | TEXT NOT NULL | ISO 8601 |

### `labels`

| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | |
| quote_id | INTEGER FK | |
| name | TEXT NOT NULL | AI-assigned label (e.g. "finance", "leadership", "resilience", "productivity") |
| | UNIQUE(quote_id, name) | Prevents duplicate labels on the same quote |

**Labels are AI-assigned**: During fetch, the AI assigns one or more labels per quote (e.g. "finance", "leadership", "resilience"). Labels replace the earlier theme/tag concept — a single mechanism for categorization, always AI-generated, stored as a many-to-many relationship. Multiple labels per quote enable richer cross-book search and daily quote filtering. User-assigned labels could be added as a future enhancement.

---

## Use Cases (6 total)

### UC1: FetchQuotes — The core use case

```
quote fetch "Thinking, Fast and Slow" --count 7
quote fetch "道德经" --count 5 --language zh
```

Given a book title, calls the AI model (with web search grounding) to retrieve the top N most popular quotes. For each quote, the AI provides: the quote text, contextual explanation, chapter, labels, and any available metadata. Also extracts book-level metadata (author, genre, year, summary).

Saves everything to the database in a single transaction (book + all quotes + labels).

- Layers: Shared `BookRepository`, `QuoteRepository`, `LabelRepository`. Internal `QuoteFetchGateway` (composes with shared AI client). Internal `FetchOperation` (complex write — creates book + N quotes + labels atomically). Internal `BookExistsQuery` (check if already cached).
- Errors: `BookAlreadyFetched` (book is already cached — use `refresh` to re-fetch), `BookNotRecognized` (LLM cannot identify the book), `InvalidQuoteCount` (must be 1-20), `AIServiceUnavailable`
- Cross-module: None — this is the foundational use case.
- Pattern value: **The signature use case.** Exercises gateway composition (AI client), complex write operation (multi-table insert), and domain validation. The `BookAlreadyFetched` error demonstrates the cache-first design.

### UC2: ListBooks — View cached books

```
quote books
quote books --genre philosophy
quote books --language zh
```

Lists all books that have been fetched, with basic metadata (title, author, quote count, when fetched).

- Layers: Internal `BookQuery` (filtered list with quote count aggregation)
- Errors: (none — empty list is a valid result)
- Pattern value: Simple read-only use case. Demonstrates an internal query with aggregation (JOIN + COUNT).

### UC3: ViewQuotes — Read cached quotes

```
quote view "Thinking, Fast and Slow"
quote view "Thinking, Fast and Slow" --rank 1
quote view "Thinking, Fast and Slow" --label resilience
```

Displays cached quotes for a book with their context, labels, and metadata. No AI call — reads entirely from cache.

- Layers: Internal `QuoteQuery` (filtered by book, rank, label)
- Errors: `BookNotFound` (not in cache — suggest running `fetch` first)
- Pattern value: Pure read use case. Contrasts with UC1 (write-heavy + gateway) to show CQRS separation.

### UC4: SearchQuotes — Cross-book search

```
quote search "courage"
quote search --label leadership
quote search --label finance
```

Searches across all cached quotes by keyword (in quote text or context) or label. Returns matching quotes grouped by book.

- Layers: Internal `SearchQuery` (cross-book text search + label filtering with JOIN across books, quotes, labels)
- Errors: (none — empty result is valid)
- Pattern value: The most complex read query. Demonstrates multi-table JOIN, text matching, and result grouping — all encapsulated in a single internal query class.

### UC5: RefreshQuotes — Re-fetch with fresh data

```
quote refresh "Thinking, Fast and Slow" --count 10
```

Re-fetches quotes for a book that's already in the cache. Replaces existing quotes with fresh ones (useful if you want more quotes or the AI has better data). Since labels are AI-generated, they are re-created on fetch — nothing is lost.

The flow:
1. Find the book (fail with `BookNotFound` if not cached)
2. Delete old quotes + labels + book record (internal operation)
3. Call `FetchQuotes::Interactor.call(title:, count:)` — succeeds because book no longer exists in cache
4. Return success

- Layers: Internal `RefreshOperation` (complex write — deletes book + quotes + labels). No gateway — delegates fetching to FetchQuotes.
- Cross-module: Calls `FetchQuotes::Interactor.call(title:, count:)` — the public interactor, never its internals
- Errors: `BookNotFound`, `AIServiceUnavailable` (propagated from FetchQuotes)
- Pattern value: Cleanest cross-module interaction example. RefreshQuotes owns the destructive part (delete), FetchQuotes owns the creative part (AI + save). Neither has boolean flags or branching logic. The cross-module call is a direct constant reference visible to CMD measurement.

### UC6: PickDailyQuote — Random daily inspiration

```
quote daily
quote daily --label finance
quote daily --label productivity
quote daily --label resilience
```

Picks a random quote from the cache for daily inspiration. Optionally filtered by label, so you can curate your daily dose — "give me a finance quote today" or "something about resilience".

Uses a date-based seed so the same "daily quote" is returned if you run it multiple times on the same day (deterministic within a day, different each day). A different label produces a different quote on the same day.

- Layers: Internal `DailyQuoteQuery` (random selection with date-based seed, optional label filter, JOIN across quotes, books, labels)
- Errors: `NoQuotesFound` (no quotes match the filter — suggest fetching more books or using a different label)
- Cross-module: None — pure read from cache
- Pattern value: Demonstrates a query with interesting selection logic (date-seeded randomness). Simple but satisfying use case that makes the tool feel like a daily companion.

---

## External Gateway

### AI Model (quote extraction + web search)

- **Shared client**: `Shared::Gateways::AiClient`
- **Two backends** (selected by config):
  - Ollama (local): `http://localhost:11434/api/generate` — for development/testing
  - Anthropic (cloud): `https://api.anthropic.com/v1/messages` + `ANTHROPIC_API_KEY` — for production quality
- **Method**: `complete(prompt:, system:, response_format: nil)`
- **Web search**: The prompt instructs the AI to ground its response in widely-cited quotes from the book, drawing on its training data. For Anthropic, we can optionally use web search tool if available.
- **Structured output**: JSON response parsed into POROs
- **Graceful degradation**: If AI unavailable, return clear error (no fallback — AI is essential for this app)

### Prompt Design

System prompt: "You are a literary expert. Extract the most popular and widely-cited quotes from books. For each quote, provide context explaining the author's intent to prevent misinterpretation. Respond in JSON."

User prompt (constructed by gateway):
```
Book: "Thinking, Fast and Slow" by Daniel Kahneman (or identify the author if not provided)
Number of quotes: 7

For this book, provide:
1. Book metadata: author, language, genre, published_year, summary (1 paragraph)
2. The top {count} most popular/widely-cited quotes, ranked by popularity

For each quote provide:
- text: the exact quote
- context: 2-3 sentences explaining what the author meant and the surrounding context
- chapter: which chapter/section (if identifiable)
- labels: 1-3 one-word labels categorizing the quote (e.g., "cognition", "leadership", "finance", "resilience")
- page_number: approximate page number (if known, otherwise null)

Respond as JSON:
{
  "book": { "author": "...", "language": "en", "genre": "...", "published_year": ..., "summary": "..." },
  "quotes": [{ "text": "...", "context": "...", "chapter": "...", "labels": ["...", "..."], "page_number": ... }]
}
```

---

## Domain Errors

| Error | Use Case | Why Interesting |
|-------|----------|----------------|
| `BookAlreadyFetched` | FetchQuotes | Cache-first design — prevents unnecessary AI calls. Details include `fetched_at` so user knows when to use `refresh` instead |
| `BookNotRecognized` | FetchQuotes | AI cannot identify the book — could be a typo or very obscure title |
| `InvalidQuoteCount` | FetchQuotes | Bounds validation (1-20). Simple but demonstrates numeric domain constraint |
| `BookNotFound` | ViewQuotes, RefreshQuotes | Cache lookup miss — different from `BookNotRecognized` (which is an AI problem) |
| `NoQuotesFound` | PickDailyQuote | Empty filter result — suggest fetching more books or different label |
| `AIServiceUnavailable` | FetchQuotes, RefreshQuotes | External dependency failure |

---

## CQRS Summary

**Shared Repos (generic CRUD)**: BookRepository, QuoteRepository, LabelRepository (3 total)

**Internal Queries (use-case-specific reads)**:
- `BookExistsQuery` (FetchQuotes) — cache check before AI call
- `BookQuery` (ListBooks) — filtered list with quote count aggregation
- `QuoteQuery` (ViewQuotes) — filtered quotes for a single book
- `SearchQuery` (SearchQuotes) — cross-book text search with label filtering
- `DailyQuoteQuery` (PickDailyQuote) — date-seeded random selection with optional label filter

(5 total)

**Internal Operations (complex writes)**:
- `FetchOperation` (FetchQuotes) — create book + N quotes + labels atomically
- `RefreshOperation` (RefreshQuotes) — delete book + quotes + labels (FetchQuotes handles re-insert)

(2 total)

**Internal Gateways**:
- `QuoteFetchGateway` (FetchQuotes, RefreshQuotes) — AI prompt construction + response parsing

(1 total)

Ratio: 5 queries to 2 operations to 1 gateway — read-heavy shape that demonstrates all three internal class types.

---

## File Layout

```
lib/token_optimal_code_patterns/
  shared/
    result.rb                           # exists
    base_interactor.rb                  # exists
    domain_error.rb                     # exists
    database.rb                         # SQLite connection
    repositories/
      book_repository.rb
      quote_repository.rb
      label_repository.rb
    gateways/
      ai_client.rb
  use_cases/
    fetch_quotes/
      interactor.rb
      errors.rb
      internals/
        quote_fetch_gateway.rb
        fetch_operation.rb
        book_exists_query.rb
    list_books/
      interactor.rb
      errors.rb
      internals/
        book_query.rb
    view_quotes/
      interactor.rb
      errors.rb
      internals/
        quote_query.rb
    search_quotes/
      interactor.rb
      errors.rb
      internals/
        search_query.rb
    pick_daily_quote/
      interactor.rb
      errors.rb
      internals/
        daily_quote_query.rb
    refresh_quotes/
      interactor.rb
      errors.rb
      internals/
        refresh_operation.rb
```

Total: ~24 files across 6 use cases + shared infrastructure.

---

## Implementation Order

1. `shared/database.rb` + schema + 3 shared repositories (infrastructure)
2. UC1: FetchQuotes — gateway + complex write (book + quotes + labels), validates full stack
3. UC2: ListBooks — simple read with aggregation
4. UC3: ViewQuotes — filtered read, pure cache access
5. UC4: SearchQuotes — most complex query, cross-book search
6. UC6: PickDailyQuote — date-seeded random query with label filter
7. UC5: RefreshQuotes — cross-module interaction, transactional delete+insert

---

## Future Use Cases (not in scope for Step 3)

These could be added later to further exercise the pattern, but are not needed for initial metrics measurement:

- **ExportQuotes** — Export to markdown/JSON/PDF by book or label
- **CompareBooks** — AI-powered thematic comparison between two books
- **RecommendBooks** — Based on themes in your quote collection, suggest similar books
- **SummarizeThemes** — AI analysis of your entire quote collection to surface recurring themes
