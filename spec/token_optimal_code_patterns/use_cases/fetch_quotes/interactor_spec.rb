# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/title_normalizer"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"
require "token_optimal_code_patterns/shared/gateways/ai_client"
require "token_optimal_code_patterns/use_cases/fetch_quotes/interactor"

RSpec.describe TokenOptimalCodePatterns::UseCases::FetchQuotes::Interactor do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  let(:quote_repo) { TokenOptimalCodePatterns::Shared::Repositories::QuoteRepository.new(db: db) }
  let(:label_repo) { TokenOptimalCodePatterns::Shared::Repositories::LabelRepository.new(db: db) }

  let(:exists_query) do
    TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::BookExistsQuery.new(book_repo: book_repo)
  end
  let(:fetch_operation) do
    TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::FetchOperation.new(
      book_repo: book_repo, quote_repo: quote_repo, label_repo: label_repo
    )
  end
  let(:ai_client) { instance_double(TokenOptimalCodePatterns::Shared::Gateways::AiClient) }
  let(:gateway) do
    TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::QuoteFetchGateway.new(client: ai_client)
  end

  let(:ai_response) do
    {
      "book" => { "author" => "Daniel Kahneman", "language" => "en", "genre" => "psychology",
                  "published_year" => 2011, "summary" => "Two systems of thought." },
      "quotes" => [
        { "text" => "Nothing in life is as important as you think it is.",
          "context" => "Focusing illusion.", "chapter" => nil,
          "labels" => ["cognition", "bias"], "page_number" => nil }
      ]
    }
  end

  def call_interactor(title: "Thinking, Fast and Slow", count: 5, language: nil)
    interactor = described_class.new(title: title, count: count, language: language)
    # Inject collaborators via instance variable override for testing
    interactor.instance_variable_set(:@_exists_query, exists_query)
    interactor.instance_variable_set(:@_gateway, gateway)
    interactor.instance_variable_set(:@_fetch_operation, fetch_operation)
    interactor.call
  end

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  # Since the interactor uses default-constructed internals, we stub at the class level
  before do
    allow(TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::BookExistsQuery)
      .to receive(:new).and_return(exists_query)
    allow(TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::QuoteFetchGateway)
      .to receive(:new).and_return(gateway)
    allow(TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::FetchOperation)
      .to receive(:new).and_return(fetch_operation)
  end

  describe "happy path" do
    before { allow(ai_client).to receive(:complete).and_return(ai_response) }

    it "returns Success with book and quote_count" do
      result = described_class.call(title: "Thinking, Fast and Slow", count: 1)
      expect(result).to be_success
      expect(result.value[:quote_count]).to eq(1)
      expect(result.value[:book]["author"]).to eq("Daniel Kahneman")
    end

    it "saves the book and quotes to the database" do
      described_class.call(title: "Thinking, Fast and Slow", count: 1)
      book = book_repo.find_by_normalized_title("thinking fast and slow")
      expect(book).not_to be_nil
      expect(quote_repo.find_by_book_id(book["id"]).length).to eq(1)
    end

    it "treats different casings of same title as duplicates" do
      allow(ai_client).to receive(:complete).and_return(ai_response)
      described_class.call(title: "Thinking, Fast and Slow", count: 1)
      result = described_class.call(title: "thinking fast and slow", count: 1)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::BookAlreadyFetched)
    end
  end

  describe "InvalidQuoteCount" do
    it "fails when count is 0" do
      result = described_class.call(title: "Any Book", count: 0)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::InvalidQuoteCount)
    end

    it "fails when count is 21" do
      result = described_class.call(title: "Any Book", count: 21)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::InvalidQuoteCount)
      expect(result.error.details[:max]).to eq(20)
    end
  end

  describe "BookAlreadyFetched" do
    it "fails when book is already in cache" do
      book_repo.save(
        title: "Thinking, Fast and Slow",
        normalized_title: "thinking fast and slow",
        fetched_at: "2026-04-09T00:00:00Z",
        created_at: "2026-04-09T00:00:00Z"
      )
      result = described_class.call(title: "Thinking, Fast and Slow", count: 5)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::BookAlreadyFetched)
      expect(result.error.details[:fetched_at]).to eq("2026-04-09T00:00:00Z")
    end
  end

  describe "AIServiceUnavailable" do
    it "fails when AI client returns nil" do
      allow(ai_client).to receive(:complete).and_return(nil)
      result = described_class.call(title: "Thinking, Fast and Slow", count: 5)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::AIServiceUnavailable)
    end
  end

  describe "BookNotRecognized" do
    it "fails when AI returns empty quotes" do
      allow(ai_client).to receive(:complete).and_return({ "book" => {}, "quotes" => [] })
      result = described_class.call(title: "Thinking, Fast and Slow", count: 5)
      expect(result).to be_failure
      expect(result.error).to be_a(TokenOptimalCodePatterns::UseCases::FetchQuotes::BookNotRecognized)
    end
  end
end
