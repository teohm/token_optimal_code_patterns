# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/use_cases/view_quotes/internals/quote_query"

RSpec.describe TokenOptimalCodePatterns::UseCases::ViewQuotes::Internals::QuoteQuery do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }
  subject(:query) { described_class.new(db: db) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  def seed_book(title: "Book", normalized_title: "book", fetched_at: "2026-04-10T00:00:00Z")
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

  describe "#call" do
    it "returns empty array when the book has no quotes" do
      book = seed_book
      expect(query.call(book_id: book.id, rank: nil, label: nil)).to eq([])
    end

    it "returns all quotes for a book as QuoteWithLabels ordered by rank ASC" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 3)
      seed_quote(book_id: book.id, rank: 1)
      seed_quote(book_id: book.id, rank: 2)

      results = query.call(book_id: book.id, rank: nil, label: nil)

      expect(results).to all(be_a(TokenOptimalCodePatterns::Shared::Models::QuoteWithLabels))
      expect(results.map(&:rank)).to eq([1, 2, 3])
    end

    it "exposes labels as an array of strings" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, labels: ["resilience", "leadership"])

      result = query.call(book_id: book.id, rank: nil, label: nil).first

      expect(result.labels).to contain_exactly("resilience", "leadership")
    end

    it "returns an empty array of labels for a quote with no labels" do
      book = seed_book
      seed_quote(book_id: book.id, rank: 1, labels: [])

      result = query.call(book_id: book.id, rank: nil, label: nil).first

      expect(result.labels).to eq([])
    end

    it "does not return quotes from other books" do
      book_a = seed_book(title: "A", normalized_title: "a")
      book_b = seed_book(title: "B", normalized_title: "b")
      seed_quote(book_id: book_a.id, rank: 1, text: "a quote")
      seed_quote(book_id: book_b.id, rank: 1, text: "b quote")

      results = query.call(book_id: book_a.id, rank: nil, label: nil)

      expect(results.map(&:text)).to eq(["a quote"])
    end

    context "with Integer rank (exact)" do
      it "returns only the matching-rank quote" do
        book = seed_book
        seed_quote(book_id: book.id, rank: 1)
        seed_quote(book_id: book.id, rank: 2)
        seed_quote(book_id: book.id, rank: 3)

        results = query.call(book_id: book.id, rank: 2, label: nil)

        expect(results.map(&:rank)).to eq([2])
      end
    end

    context "with Range rank" do
      it "returns ranks within an inclusive range (1..3)" do
        book = seed_book
        (1..5).each { |r| seed_quote(book_id: book.id, rank: r) }

        results = query.call(book_id: book.id, rank: 1..3, label: nil)

        expect(results.map(&:rank)).to eq([1, 2, 3])
      end

      it "respects exclusive end (1...3)" do
        book = seed_book
        (1..5).each { |r| seed_quote(book_id: book.id, rank: r) }

        results = query.call(book_id: book.id, rank: 1...3, label: nil)

        expect(results.map(&:rank)).to eq([1, 2])
      end

      it "returns ranks from an endless range (3..)" do
        book = seed_book
        (1..5).each { |r| seed_quote(book_id: book.id, rank: r) }

        results = query.call(book_id: book.id, rank: 3.., label: nil)

        expect(results.map(&:rank)).to eq([3, 4, 5])
      end

      it "returns ranks from a beginless range (..2)" do
        book = seed_book
        (1..5).each { |r| seed_quote(book_id: book.id, rank: r) }

        results = query.call(book_id: book.id, rank: ..2, label: nil)

        expect(results.map(&:rank)).to eq([1, 2])
      end
    end

    context "with an invalid rank type" do
      it "raises ArgumentError" do
        book = seed_book
        seed_quote(book_id: book.id, rank: 1)

        expect {
          query.call(book_id: book.id, rank: "bad", label: nil)
        }.to raise_error(ArgumentError, /rank must be Integer, Range, or nil/)
      end
    end

    context "with label filter" do
      it "returns only quotes that have the label, with their full label list preserved" do
        book = seed_book
        seed_quote(book_id: book.id, rank: 1, labels: ["resilience", "leadership"])
        seed_quote(book_id: book.id, rank: 2, labels: ["finance"])
        seed_quote(book_id: book.id, rank: 3, labels: ["resilience", "cognition"])

        results = query.call(book_id: book.id, rank: nil, label: "resilience")

        expect(results.map(&:rank)).to eq([1, 3])
        expect(results.map { |q| q.labels.sort }).to eq([
          %w[leadership resilience],
          %w[cognition resilience]
        ])
      end
    end

    context "with combined rank and label filters" do
      it "returns the intersection" do
        book = seed_book
        seed_quote(book_id: book.id, rank: 1, labels: ["resilience"])
        seed_quote(book_id: book.id, rank: 2, labels: ["resilience"])
        seed_quote(book_id: book.id, rank: 3, labels: ["finance"])
        seed_quote(book_id: book.id, rank: 4, labels: ["resilience"])

        results = query.call(book_id: book.id, rank: 1..3, label: "resilience")

        expect(results.map(&:rank)).to eq([1, 2])
      end
    end
  end
end
