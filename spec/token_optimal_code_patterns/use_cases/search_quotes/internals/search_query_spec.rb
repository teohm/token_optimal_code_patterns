# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/use_cases/search_quotes/internals/search_query"

RSpec.describe TokenOptimalCodePatterns::UseCases::SearchQuotes::Internals::SearchQuery do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }
  subject(:query) { described_class.new(db: db) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  def seed_book(title: "Book", fetched_at: "2026-04-10T00:00:00Z")
    normalized = TokenOptimalCodePatterns::Shared::TitleNormalizer.normalize(title)
    book_repo.save(
      title: title, normalized_title: normalized,
      fetched_at: fetched_at, created_at: fetched_at
    )
  end

  def seed_quote(book_id:, rank:, text: "q#{rank}", context: "ctx", labels: [], created_at: "2026-04-10T00:00:00Z")
    quote = quote_repo.save(
      book_id: book_id, text: text, context: context,
      rank: rank, created_at: created_at
    )
    labels.each { |name| label_repo.save(quote_id: quote.id, name: name) }
    quote
  end

  describe "#call — filtered mode" do
    it "returns empty array when no data exists" do
      expect(query.call(keyword: "anything", label: nil)).to eq([])
    end

    it "matches keyword in quote text across multiple books" do
      book_a = seed_book(title: "Alpha")
      book_b = seed_book(title: "Beta")
      seed_quote(book_id: book_a.id, rank: 1, text: "Courage is key")
      seed_quote(book_id: book_b.id, rank: 1, text: "Fear is the mind-killer")

      results = query.call(keyword: "courage", label: nil)

      expect(results.length).to eq(1)
      expect(results.first.text).to eq("Courage is key")
    end

    it "matches keyword case-insensitively" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "Courage is the first of human qualities")

      results = query.call(keyword: "COURAGE", label: nil)

      expect(results.length).to eq(1)
    end

    it "matches keyword in context, not just text" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "Ignorance is bliss", context: "About courage in the face of fear")

      results = query.call(keyword: "courage", label: nil)

      expect(results.length).to eq(1)
      expect(results.first.text).to eq("Ignorance is bliss")
    end

    it "escapes LIKE wildcards in user input so % is literal" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "100% committed")
      seed_quote(book_id: book.id, rank: 2, text: "hello world")

      results = query.call(keyword: "100%", label: nil)

      expect(results.map(&:text)).to eq(["100% committed"])
    end

    it "filters by label across books" do
      book_a = seed_book(title: "Alpha")
      book_b = seed_book(title: "Beta")
      seed_quote(book_id: book_a.id, rank: 1, labels: ["leadership"])
      seed_quote(book_id: book_b.id, rank: 1, labels: ["finance"])

      results = query.call(keyword: nil, label: "leadership")

      expect(results.length).to eq(1)
      expect(results.first.book_title).to eq("Alpha")
    end

    it "preserves full label list when filtering by label (subquery pattern)" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, labels: ["leadership", "resilience"])
      seed_quote(book_id: book.id, rank: 2, labels: ["finance"])

      results = query.call(keyword: nil, label: "leadership")

      expect(results.length).to eq(1)
      expect(results.first.labels).to contain_exactly("leadership", "resilience")
    end

    it "returns intersection when keyword + label are both provided" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "Courage matters", labels: ["leadership"])
      seed_quote(book_id: book.id, rank: 2, text: "Courage again", labels: ["finance"])
      seed_quote(book_id: book.id, rank: 3, text: "Unrelated", labels: ["leadership"])

      results = query.call(keyword: "courage", label: "leadership")

      expect(results.length).to eq(1)
      expect(results.first.text).to eq("Courage matters")
    end

    it "applies no LIMIT in filtered mode" do
      book = seed_book
      15.times { |i| seed_quote(book_id: book.id, rank: i + 1, text: "Match #{i}", labels: ["tag"]) }

      results = query.call(keyword: nil, label: "tag")

      expect(results.length).to eq(15)
    end

    it "orders by books.title ASC then quotes.rank ASC" do
      zeta = seed_book(title: "Zeta")
      alpha = seed_book(title: "Alpha")
      seed_quote(book_id: zeta.id, rank: 2, text: "Z2", labels: ["tag"])
      seed_quote(book_id: zeta.id, rank: 1, text: "Z1", labels: ["tag"])
      seed_quote(book_id: alpha.id, rank: 3, text: "A3", labels: ["tag"])
      seed_quote(book_id: alpha.id, rank: 1, text: "A1", labels: ["tag"])

      results = query.call(keyword: nil, label: "tag")

      expect(results.map(&:text)).to eq(%w[A1 A3 Z1 Z2])
      expect(results.map(&:book_title)).to eq(%w[Alpha Alpha Zeta Zeta])
    end

    it "returns SearchResult instances" do
      book = seed_book(title: "Alpha")
      seed_quote(book_id: book.id, rank: 1, text: "found", labels: ["tag"])

      results = query.call(keyword: "found", label: nil)

      expect(results.first).to be_a(TokenOptimalCodePatterns::Shared::Models::SearchResult)
      expect(results.first.labels).to be_a(Array)
      expect(results.first.book_title).to eq("Alpha")
    end

    it "returns empty labels array for a quote with no labels" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "found", labels: [])

      results = query.call(keyword: "found", label: nil)

      expect(results.first.labels).to eq([])
    end
  end

  describe "#call — feed mode (no filters)" do
    it "returns empty array when no data exists" do
      expect(query.call(keyword: nil, label: nil)).to eq([])
    end

    it "returns only rank-1 quotes" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, text: "top")
      seed_quote(book_id: book.id, rank: 2, text: "second")
      seed_quote(book_id: book.id, rank: 3, text: "third")

      results = query.call(keyword: nil, label: nil)

      expect(results.map(&:rank)).to eq([1])
      expect(results.first.text).to eq("top")
    end

    it "orders by created_at DESC" do
      old_book = seed_book(title: "Old")
      new_book = seed_book(title: "New")
      seed_quote(book_id: old_book.id, rank: 1, created_at: "2026-01-01T00:00:00Z")
      seed_quote(book_id: new_book.id, rank: 1, created_at: "2026-04-01T00:00:00Z")

      results = query.call(keyword: nil, label: nil)

      expect(results.map(&:book_title)).to eq(%w[New Old])
    end

    it "limits to 10 results" do
      12.times do |i|
        book = seed_book(title: "Book #{format("%02d", i)}", fetched_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
        seed_quote(book_id: book.id, rank: 1, created_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
      end

      results = query.call(keyword: nil, label: nil)

      expect(results.length).to eq(10)
    end

    it "returns the 10 newest rank-1 quotes, excluding the oldest" do
      12.times do |i|
        book = seed_book(title: "Book #{format("%02d", i)}", fetched_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
        seed_quote(book_id: book.id, rank: 1, text: "Quote #{i}", created_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
      end

      results = query.call(keyword: nil, label: nil)

      texts = results.map(&:text)
      expect(texts).not_to include("Quote 0", "Quote 1")
      expect(texts).to include("Quote 11", "Quote 10")
    end

    it "excludes rank > 1 even when recently created" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 5, text: "high rank recent", created_at: "2026-12-31T00:00:00Z")
      seed_quote(book_id: book.id, rank: 1, text: "top rank old", created_at: "2026-01-01T00:00:00Z")

      results = query.call(keyword: nil, label: nil)

      expect(results.map(&:text)).to eq(["top rank old"])
    end
  end
end
