# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/use_cases/list_books/internals/book_query"

RSpec.describe TokenOptimalCodePatterns::UseCases::ListBooks::Internals::BookQuery do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  subject(:query) { described_class.new(db: db) }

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

  describe "#call" do
    context "with no filters" do
      it "returns all books as BookListing objects" do
        seed_book(title: "Book A", normalized_title: "book a")
        seed_book(title: "Book B", normalized_title: "book b")
        results = query.call(genre: nil, language: nil)
        expect(results.length).to eq(2)
        expect(results).to all(be_a(TokenOptimalCodePatterns::Shared::Models::BookListing))
      end

      it "returns empty array when no books exist" do
        expect(query.call(genre: nil, language: nil)).to be_empty
      end

      it "orders by fetched_at descending" do
        seed_book(title: "Older", normalized_title: "older", fetched_at: "2026-04-08T00:00:00Z")
        seed_book(title: "Newer", normalized_title: "newer", fetched_at: "2026-04-10T00:00:00Z")
        results = query.call(genre: nil, language: nil)
        expect(results.map(&:title)).to eq(["Newer", "Older"])
      end
    end

    context "with quote_count" do
      it "counts quotes for a book" do
        seed_book(title: "Meditations", normalized_title: "meditations", quote_count: 3)
        result = query.call(genre: nil, language: nil).first
        expect(result.quote_count).to eq(3)
      end

      it "returns quote_count of 0 for a book with no quotes" do
        seed_book(title: "Meditations", normalized_title: "meditations", quote_count: 0)
        result = query.call(genre: nil, language: nil).first
        expect(result.quote_count).to eq(0)
      end
    end

    context "with genre filter" do
      it "returns only books matching the genre" do
        seed_book(title: "Stoic Book", normalized_title: "stoic book", genre: "philosophy")
        seed_book(title: "Psych Book", normalized_title: "psych book", genre: "psychology")
        results = query.call(genre: "philosophy", language: nil)
        expect(results.map(&:title)).to contain_exactly("Stoic Book")
      end
    end

    context "with language filter" do
      it "returns only books matching the language" do
        seed_book(title: "English Book", normalized_title: "english book", language: "en")
        seed_book(title: "Chinese Book", normalized_title: "chinese book", language: "zh")
        results = query.call(genre: nil, language: "zh")
        expect(results.map(&:title)).to contain_exactly("Chinese Book")
      end
    end

    context "with both filters" do
      it "returns intersection of genre and language" do
        seed_book(title: "En Philosophy", normalized_title: "en philosophy", genre: "philosophy", language: "en")
        seed_book(title: "Zh Philosophy", normalized_title: "zh philosophy", genre: "philosophy", language: "zh")
        seed_book(title: "En Psychology", normalized_title: "en psychology", genre: "psychology", language: "en")
        results = query.call(genre: "philosophy", language: "en")
        expect(results.map(&:title)).to contain_exactly("En Philosophy")
      end
    end
  end
end
