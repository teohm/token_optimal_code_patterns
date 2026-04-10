# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"

RSpec.describe TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  subject(:repo) { described_class.new(db: db) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  let(:book) do
    book_repo.save(
      title: "Atomic Habits", normalized_title: "atomic habits",
      fetched_at: "2026-04-10T00:00:00Z", created_at: "2026-04-10T00:00:00Z"
    )
  end

  let(:attrs) do
    {
      book_id: book.id,
      text: "You do not rise to the level of your goals.",
      context: "Habits matter more than goals.",
      rank: 1,
      created_at: "2026-04-10T00:00:00Z"
    }
  end

  describe "#save" do
    it "returns a Quote with an id" do
      result = repo.save(**attrs)
      expect(result).to be_a(TokenOptimalCodePatterns::Shared::Models::Quote)
      expect(result.id).to be_an(Integer)
    end

    it "persists the quote fields" do
      result = repo.save(**attrs)
      expect(result.text).to eq("You do not rise to the level of your goals.")
      expect(result.rank).to eq(1)
    end
  end

  describe "#find" do
    it "retrieves a saved quote by id" do
      saved = repo.save(**attrs)
      expect(repo.find(saved.id).text).to eq(attrs[:text])
    end

    it "returns nil for missing id" do
      expect(repo.find(9999)).to be_nil
    end
  end

  describe "#find_by_book_id" do
    it "returns all quotes for a book ordered by rank" do
      repo.save(**attrs.merge(rank: 2, text: "Second quote"))
      repo.save(**attrs.merge(rank: 1, text: "First quote"))
      results = repo.find_by_book_id(book.id)
      expect(results.map(&:rank)).to eq([1, 2])
    end

    it "returns empty array when book has no quotes" do
      expect(repo.find_by_book_id(book.id)).to be_empty
    end
  end

  describe "#delete_by_book_id" do
    it "removes all quotes for a book" do
      repo.save(**attrs)
      repo.delete_by_book_id(book.id)
      expect(repo.find_by_book_id(book.id)).to be_empty
    end
  end
end
