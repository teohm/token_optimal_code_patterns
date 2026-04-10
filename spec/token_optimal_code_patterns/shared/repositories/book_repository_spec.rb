# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/repositories/book_repository"

RSpec.describe TokenOptimalCodePatterns::Shared::Repositories::BookRepository do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  subject(:repo) { described_class.new(db: db) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  let(:attrs) do
    {
      title: "Thinking, Fast and Slow",
      normalized_title: "thinking fast and slow",
      author: "Daniel Kahneman",
      language: "en",
      genre: "psychology",
      published_year: 2011,
      summary: "A book about thinking.",
      fetched_at: "2026-04-10T00:00:00Z",
      created_at: "2026-04-10T00:00:00Z"
    }
  end

  describe "#save" do
    it "returns a Book with an id" do
      result = repo.save(**attrs)
      expect(result).to be_a(TokenOptimalCodePatterns::Shared::Models::Book)
      expect(result.id).to be_an(Integer)
    end

    it "persists all fields" do
      result = repo.save(**attrs)
      expect(result.title).to eq("Thinking, Fast and Slow")
      expect(result.author).to eq("Daniel Kahneman")
      expect(result.published_year).to eq(2011)
    end
  end

  describe "#find" do
    it "retrieves a saved record by id" do
      saved = repo.save(**attrs)
      found = repo.find(saved.id)
      expect(found.normalized_title).to eq("thinking fast and slow")
    end

    it "returns nil for a missing id" do
      expect(repo.find(9999)).to be_nil
    end
  end

  describe "#find_by_normalized_title" do
    it "retrieves a saved record by normalized title" do
      repo.save(**attrs)
      found = repo.find_by_normalized_title("thinking fast and slow")
      expect(found.title).to eq("Thinking, Fast and Slow")
    end

    it "returns nil when not found" do
      expect(repo.find_by_normalized_title("unknown title")).to be_nil
    end
  end

  describe "#delete" do
    it "removes the record" do
      saved = repo.save(**attrs)
      repo.delete(saved.id)
      expect(repo.find(saved.id)).to be_nil
    end
  end

  describe "unique constraint on normalized_title" do
    it "raises on duplicate normalized_title" do
      repo.save(**attrs)
      expect { repo.save(**attrs) }.to raise_error(SQLite3::ConstraintException)
    end
  end
end
