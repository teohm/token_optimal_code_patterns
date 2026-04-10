# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/use_cases/list_books/interactor"

RSpec.describe TokenOptimalCodePatterns::UseCases::ListBooks::Interactor do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }

  before do
    allow(TokenOptimalCodePatterns::Shared::Database).to receive(:connection).and_return(db)
  end

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  def seed_book(title:, normalized_title:, genre: nil, language: nil, fetched_at: "2026-04-10T00:00:00Z", quote_count: 0)
    book = book_repo.save(
      title: title, normalized_title: normalized_title,
      genre: genre, language: language,
      fetched_at: fetched_at, created_at: fetched_at
    )
    quote_count.times do |i|
      quote_repo.save(book_id: book.id, text: "q#{i}", context: "c", rank: i + 1, created_at: fetched_at)
    end
    book
  end

  it "always returns Result::Success" do
    result = described_class.call
    expect(result).to be_success
  end

  it "returns success with empty array when no books exist" do
    result = described_class.call
    expect(result.value).to eq([])
  end

  it "returns all books as BookListing objects" do
    seed_book(title: "Book A", normalized_title: "book a")
    seed_book(title: "Book B", normalized_title: "book b")
    result = described_class.call
    expect(result.value.length).to eq(2)
    expect(result.value).to all(be_a(TokenOptimalCodePatterns::Shared::Models::BookListing))
  end

  it "each listing responds to book attributes and quote_count" do
    seed_book(title: "Meditations", normalized_title: "meditations", genre: "philosophy", quote_count: 3)
    listing = described_class.call.value.first
    expect(listing.title).to eq("Meditations")
    expect(listing.genre).to eq("philosophy")
    expect(listing.quote_count).to eq(3)
  end

  it "filters by genre when provided" do
    seed_book(title: "Stoic Book", normalized_title: "stoic book", genre: "philosophy")
    seed_book(title: "Psych Book", normalized_title: "psych book", genre: "psychology")
    result = described_class.call(genre: "philosophy")
    expect(result.value.map(&:title)).to contain_exactly("Stoic Book")
  end

  it "filters by language when provided" do
    seed_book(title: "English Book", normalized_title: "english book", language: "en")
    seed_book(title: "Chinese Book", normalized_title: "chinese book", language: "zh")
    result = described_class.call(language: "zh")
    expect(result.value.map(&:title)).to contain_exactly("Chinese Book")
  end

  it "orders results by fetched_at descending" do
    seed_book(title: "Older", normalized_title: "older", fetched_at: "2026-04-08T00:00:00Z")
    seed_book(title: "Newer", normalized_title: "newer", fetched_at: "2026-04-10T00:00:00Z")
    result = described_class.call
    expect(result.value.map(&:title)).to eq(["Newer", "Older"])
  end
end
