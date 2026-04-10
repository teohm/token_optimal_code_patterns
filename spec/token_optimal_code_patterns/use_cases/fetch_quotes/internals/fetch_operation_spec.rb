# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/title_normalizer"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/use_cases/fetch_quotes/internals/fetch_operation"

RSpec.describe TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::FetchOperation do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }
  subject(:operation) { described_class.new(book_repo: book_repo, quote_repo: quote_repo, label_repo: label_repo) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  let(:ai_response) do
    {
      "book" => { "author" => "Marcus Aurelius", "language" => "en", "genre" => "philosophy",
                  "published_year" => 180, "summary" => "Stoic reflections." },
      "quotes" => [
        { "text" => "You have power over your mind.", "context" => "Stoic principle.",
          "chapter" => "Book 6", "labels" => ["stoicism", "mindset"], "page_number" => nil },
        { "text" => "Waste no more time arguing.", "context" => "On action.",
          "chapter" => "Book 8", "labels" => ["action"], "page_number" => nil }
      ]
    }
  end

  describe "#call" do
    it "creates the book record and returns it with an id" do
      book = operation.call(title: "Meditations", ai_response: ai_response)
      expect(book["id"]).to be_an(Integer)
      expect(book["author"]).to eq("Marcus Aurelius")
    end

    it "saves all quotes with correct ranks" do
      book = operation.call(title: "Meditations", ai_response: ai_response)
      quotes = quote_repo.find_by_book_id(book["id"])
      expect(quotes.length).to eq(2)
      expect(quotes.map { |q| q["rank"] }).to eq([1, 2])
    end

    it "saves labels for each quote" do
      book = operation.call(title: "Meditations", ai_response: ai_response)
      quotes = quote_repo.find_by_book_id(book["id"])
      labels = label_repo.find_by_quote_id(quotes.first["id"])
      expect(labels.map { |l| l["name"] }).to contain_exactly("stoicism", "mindset")
    end

    it "normalizes the title for normalized_title" do
      book = operation.call(title: "Meditations", ai_response: ai_response)
      expect(book["normalized_title"]).to eq("meditations")
    end

    it "sets ISO 8601 timestamps" do
      book = operation.call(title: "Meditations", ai_response: ai_response)
      expect(book["fetched_at"]).to match(/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z/)
    end

    it "rolls back on failure leaving no records" do
      allow(quote_repo).to receive(:save).and_raise(SQLite3::Exception, "simulated failure")
      expect { operation.call(title: "Meditations", ai_response: ai_response) }.to raise_error(SQLite3::Exception)
      expect(book_repo.find_by_normalized_title("meditations")).to be_nil
    end
  end
end
