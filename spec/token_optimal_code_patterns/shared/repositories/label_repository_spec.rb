# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"

RSpec.describe TokenOptimalCodePatterns::Shared::Repositories::LabelRepository do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  subject(:repo) { described_class.new(db: db) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  let(:quote) do
    book = book_repo.save(
      title: "Meditations", normalized_title: "meditations",
      fetched_at: "2026-04-10T00:00:00Z", created_at: "2026-04-10T00:00:00Z"
    )
    quote_repo.save(
      book_id: book["id"], text: "You have power over your mind.",
      context: "Stoic philosophy.", rank: 1, created_at: "2026-04-10T00:00:00Z"
    )
  end

  describe "#save" do
    it "saves a label for a quote" do
      repo.save(quote_id: quote["id"], name: "stoicism")
      labels = repo.find_by_quote_id(quote["id"])
      expect(labels.map { |l| l["name"] }).to include("stoicism")
    end

    it "silently ignores duplicate labels" do
      repo.save(quote_id: quote["id"], name: "stoicism")
      expect { repo.save(quote_id: quote["id"], name: "stoicism") }.not_to raise_error
      labels = repo.find_by_quote_id(quote["id"])
      expect(labels.count).to eq(1)
    end
  end

  describe "#find_by_quote_id" do
    it "returns all labels for a quote" do
      repo.save(quote_id: quote["id"], name: "stoicism")
      repo.save(quote_id: quote["id"], name: "mindset")
      labels = repo.find_by_quote_id(quote["id"])
      expect(labels.map { |l| l["name"] }).to contain_exactly("stoicism", "mindset")
    end

    it "returns empty array when quote has no labels" do
      expect(repo.find_by_quote_id(quote["id"])).to be_empty
    end
  end

  describe "#delete_by_quote_id" do
    it "removes all labels for a quote" do
      repo.save(quote_id: quote["id"], name: "stoicism")
      repo.delete_by_quote_id(quote["id"])
      expect(repo.find_by_quote_id(quote["id"])).to be_empty
    end
  end
end
