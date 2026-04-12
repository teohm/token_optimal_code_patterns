# frozen_string_literal: true

require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/title_normalizer"
require "token_optimal_code_patterns/shared/gateways/ai_client"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/shared/repositories/quote_repository"
require "token_optimal_code_patterns/shared/repositories/label_repository"

TOCP = TokenOptimalCodePatterns unless defined?(TOCP)

# Helpers shared across all feature specs. Included only for specs under spec/features/.
module FeatureHelpers
  # Repositories backed by the in-memory DB that the before hook injects.
  # Called lazily per example so the stub is already in place when first used.
  def book_repo
    @book_repo ||= TOCP::Shared::Repositories::BookRepository.new
  end

  def quote_repo
    @quote_repo ||= TOCP::Shared::Repositories::QuoteRepository.new
  end

  def label_repo
    @label_repo ||= TOCP::Shared::Repositories::LabelRepository.new
  end

  # Stubs only the outbound AI HTTP call. QuoteFetchGateway itself (prompt
  # building + JSON parsing) runs for real; only AiClient#complete is faked.
  # Callers must have already required the FetchQuotes interactor so the
  # Internals::QuoteFetchGateway constant is defined.
  def stub_ai_client_response(response_hash)
    ai_client = instance_double(TOCP::Shared::Gateways::AiClient)
    allow(ai_client).to receive(:complete).and_return(response_hash)
    gateway = TOCP::UseCases::FetchQuotes::Internals::QuoteFetchGateway.new(client: ai_client)
    allow(TOCP::UseCases::FetchQuotes::Internals::QuoteFetchGateway).to receive(:new).and_return(gateway)
  end

  # Returns a minimal but valid AI response hash. Override only the keys that
  # matter for a specific scenario.
  def default_ai_response(title:, count:, language: "en")
    {
      "book" => {
        "author" => "Test Author",
        "language" => language,
        "genre" => "philosophy",
        "published_year" => 2000,
        "summary" => "A test book summary."
      },
      "quotes" => count.times.map do |i|
        {
          "text" => "Quote #{i + 1} from #{title}",
          "context" => "Context explaining quote #{i + 1}.",
          "chapter" => nil,
          "labels" => ["resilience", "leadership"],
          "page_number" => nil
        }
      end
    }
  end

  # Seed helpers — use these instead of going through a use-case interactor
  # when the scenario is testing a *read* use case and the seed data is
  # irrelevant to what's under test.
  def seed_book(title:, genre: nil, language: nil, fetched_at: "2026-04-11T00:00:00Z")
    normalized = TOCP::Shared::TitleNormalizer.normalize(title)
    book_repo.save(
      title: title, normalized_title: normalized,
      genre: genre, language: language,
      fetched_at: fetched_at, created_at: fetched_at
    )
  end

  def seed_quote(book_id:, rank:, text: "Quote #{rank}", context: "Context.", labels: [], created_at: "2026-04-11T00:00:00Z")
    quote = quote_repo.save(
      book_id: book_id, text: text, context: context,
      rank: rank, created_at: created_at
    )
    labels.each { |name| label_repo.save(quote_id: quote.id, name: name) }
    quote
  end
end

RSpec.configure do |config|
  config.include FeatureHelpers, file_path: %r{spec/features/}

  # Each feature example gets a fresh in-memory DB. Stubbing Database.connection
  # ensures every repo and internal that calls Database.connection uses the same
  # in-memory instance — no on-disk file, no cross-example state.
  config.before(:each, file_path: %r{spec/features/}) do
    db = TOCP::Shared::Database.connection(path: ":memory:")
    allow(TOCP::Shared::Database).to receive(:connection).and_return(db)
  end

  config.after(:each, file_path: %r{spec/features/}) do
    TOCP::Shared::Database.reset!
  end
end
