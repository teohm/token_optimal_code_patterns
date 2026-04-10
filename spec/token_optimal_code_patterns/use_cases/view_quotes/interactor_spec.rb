# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/use_cases/view_quotes/interactor"

RSpec.describe TokenOptimalCodePatterns::UseCases::ViewQuotes::Interactor do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }

  before do
    allow(TokenOptimalCodePatterns::Shared::Database).to receive(:connection).and_return(db)
  end

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  def seed_book(title:, normalized_title:, fetched_at: "2026-04-10T00:00:00Z")
    book_repo.save(
      title: title, normalized_title: normalized_title,
      fetched_at: fetched_at, created_at: fetched_at
    )
  end

  def seed_quote(book_id:, rank:, text: "q#{rank}", labels: [])
    quote = quote_repo.save(
      book_id: book_id, text: text, context: "ctx",
      rank: rank, created_at: "2026-04-10T00:00:00Z"
    )
    labels.each { |name| label_repo.save(quote_id: quote.id, name: name) }
    quote
  end

  it "returns Failure with BookNotFound when title is not in cache" do
    result = described_class.call(title: "Nothing Here")

    expect(result).to be_failure
    expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::ViewQuotes::BookNotFound)
  end

  it "normalizes the title when looking up the book" do
    book = seed_book(title: "Thinking, Fast and Slow", normalized_title: "thinking fast and slow")
    seed_quote(book_id: book.id, rank: 1)

    result = described_class.call(title: "  THINKING, FAST AND SLOW!  ")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
  end

  it "returns Success with empty array when book exists but has no quotes" do
    seed_book(title: "Empty", normalized_title: "empty")

    result = described_class.call(title: "Empty")

    expect(result).to be_success
    expect(result.value).to eq([])
  end

  it "returns Success with QuoteWithLabels instances when quotes exist" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    seed_quote(book_id: book.id, rank: 1, labels: ["stoicism"])
    seed_quote(book_id: book.id, rank: 2, labels: ["resilience"])

    result = described_class.call(title: "Meditations")

    expect(result).to be_success
    expect(result.value).to all(be_a(TokenOptimalCodePatterns::Shared::Models::QuoteWithLabels))
    expect(result.value.map(&:rank)).to eq([1, 2])
  end

  it "passes an Integer rank filter through to the query" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    seed_quote(book_id: book.id, rank: 1)
    seed_quote(book_id: book.id, rank: 2)

    result = described_class.call(title: "Meditations", rank: 1)

    expect(result.value.map(&:rank)).to eq([1])
  end

  it "passes a Range rank filter through to the query" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    (1..5).each { |r| seed_quote(book_id: book.id, rank: r) }

    result = described_class.call(title: "Meditations", rank: 1..3)

    expect(result.value.map(&:rank)).to eq([1, 2, 3])
  end

  it "passes a label filter through to the query" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    seed_quote(book_id: book.id, rank: 1, labels: ["resilience"])
    seed_quote(book_id: book.id, rank: 2, labels: ["cognition"])

    result = described_class.call(title: "Meditations", label: "resilience")

    expect(result.value.map(&:rank)).to eq([1])
  end

  it "combines rank and label filters" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    seed_quote(book_id: book.id, rank: 1, labels: ["resilience"])
    seed_quote(book_id: book.id, rank: 2, labels: ["resilience"])
    seed_quote(book_id: book.id, rank: 3, labels: ["finance"])
    seed_quote(book_id: book.id, rank: 4, labels: ["resilience"])

    result = described_class.call(title: "Meditations", rank: 1..3, label: "resilience")

    expect(result.value.map(&:rank)).to eq([1, 2])
  end

  it "returns Success (not Failure) when filters match nothing but book exists" do
    book = seed_book(title: "Meditations", normalized_title: "meditations")
    seed_quote(book_id: book.id, rank: 1, labels: ["stoicism"])

    result = described_class.call(title: "Meditations", label: "finance")

    expect(result).to be_success
    expect(result.value).to eq([])
  end
end
