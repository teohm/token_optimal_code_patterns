# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/use_cases/search_quotes/interactor"

RSpec.describe TokenOptimalCodePatterns::UseCases::SearchQuotes::Interactor do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }

  before do
    allow(TokenOptimalCodePatterns::Shared::Database).to receive(:connection).and_return(db)
  end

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

  it "returns Success with matching quotes for a keyword in text" do
    book_a = seed_book(title: "Alpha")
    book_b = seed_book(title: "Beta")
    seed_quote(book_id: book_a.id, rank: 1, text: "Courage is key")
    seed_quote(book_id: book_b.id, rank: 1, text: "Fear is the mind-killer")

    result = described_class.call(keyword: "courage")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
    expect(result.value.first.text).to eq("Courage is key")
  end

  it "matches keyword case-insensitively" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "Courage is the first of human qualities")

    result = described_class.call(keyword: "COURAGE")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
  end

  it "matches keyword in context, not just text" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "Ignorance is bliss", context: "About courage in the face of fear")

    result = described_class.call(keyword: "courage")

    expect(result).to be_success
    expect(result.value.first.text).to eq("Ignorance is bliss")
  end

  it "escapes LIKE wildcards so % in user input is literal" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "100% committed")
    seed_quote(book_id: book.id, rank: 2, text: "hello world")

    result = described_class.call(keyword: "100%")

    expect(result).to be_success
    expect(result.value.map(&:text)).to eq(["100% committed"])
  end

  it "filters by label across books" do
    book_a = seed_book(title: "Alpha")
    book_b = seed_book(title: "Beta")
    seed_quote(book_id: book_a.id, rank: 1, labels: ["leadership"])
    seed_quote(book_id: book_b.id, rank: 1, labels: ["finance"])

    result = described_class.call(label: "leadership")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
  end

  it "preserves full label list when filtering by label (subquery pattern guard)" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, labels: ["leadership", "resilience"])

    result = described_class.call(label: "leadership")

    expect(result.value.first.labels).to contain_exactly("leadership", "resilience")
  end

  it "returns intersection when keyword + label are both provided" do
    book_a = seed_book(title: "Alpha")
    book_b = seed_book(title: "Beta")
    seed_quote(book_id: book_a.id, rank: 1, text: "Courage matters", labels: ["leadership"])
    seed_quote(book_id: book_a.id, rank: 2, text: "Courage again", labels: ["finance"])
    seed_quote(book_id: book_b.id, rank: 1, text: "Unrelated", labels: ["leadership"])
    seed_quote(book_id: book_b.id, rank: 2, text: "Also unrelated", labels: ["finance"])

    result = described_class.call(keyword: "courage", label: "leadership")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
    expect(result.value.first.text).to eq("Courage matters")
  end

  it "returns Success with empty array when keyword + label match nothing" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "Unrelated", labels: ["finance"])

    result = described_class.call(keyword: "courage", label: "leadership")

    expect(result).to be_success
    expect(result.value).to eq([])
  end

  it "returns only rank-1 quotes in no-filter feed mode" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "top")
    seed_quote(book_id: book.id, rank: 2, text: "second")
    seed_quote(book_id: book.id, rank: 3, text: "third")

    result = described_class.call

    expect(result).to be_success
    expect(result.value.map(&:text)).to eq(["top"])
  end

  it "limits feed mode to 10 results ordered by created_at DESC" do
    12.times do |i|
      book = seed_book(title: "Book #{format("%02d", i)}", fetched_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
      seed_quote(book_id: book.id, rank: 1, created_at: "2026-01-#{format("%02d", i + 1)}T00:00:00Z")
    end

    result = described_class.call

    expect(result).to be_success
    expect(result.value.length).to eq(10)
  end

  it "returns Success with empty array when no data exists" do
    result = described_class.call(keyword: "anything")

    expect(result).to be_success
    expect(result.value).to eq([])
  end

  it "treats empty string keyword as no-filter (feed mode)" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "top")
    seed_quote(book_id: book.id, rank: 2, text: "second")

    result = described_class.call(keyword: "")

    expect(result).to be_success
    expect(result.value.map(&:rank)).to eq([1])
  end

  it "treats whitespace-only keyword as no-filter (feed mode)" do
    book = seed_book
    seed_quote(book_id: book.id, rank: 1, text: "top")
    seed_quote(book_id: book.id, rank: 2, text: "second")

    result = described_class.call(keyword: "   ")

    expect(result).to be_success
    expect(result.value.map(&:rank)).to eq([1])
  end

  it "returns SearchResult instances with book_title" do
    book = seed_book(title: "Thinking, Fast and Slow")
    seed_quote(book_id: book.id, rank: 1, text: "Nothing in life is as important.", labels: ["cognition"])

    result = described_class.call(keyword: "important")

    expect(result.value).to all(be_a(TokenOptimalCodePatterns::Shared::Models::SearchResult))
    expect(result.value.first.book_title).to eq("Thinking, Fast and Slow")
  end
end
