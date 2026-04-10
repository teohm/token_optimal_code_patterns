# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/database"
require "token_optimal_code_patterns/shared/title_normalizer"
require "token_optimal_code_patterns/shared/repositories/book_repository"
require "token_optimal_code_patterns/use_cases/fetch_quotes/internals/book_exists_query"

RSpec.describe TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::BookExistsQuery do
  let(:db) { TokenOptimalCodePatterns::Shared::Database.connection(path: ":memory:") }
  let(:book_repo) { TokenOptimalCodePatterns::Shared::Repositories::BookRepository.new(db: db) }
  subject(:query) { described_class.new(book_repo: book_repo) }

  after(:each) { TokenOptimalCodePatterns::Shared::Database.reset! }

  it "returns nil when book does not exist" do
    expect(query.call(title: "Unknown Book")).to be_nil
  end

  it "returns the book hash when it exists" do
    book_repo.save(
      title: "Thinking, Fast and Slow",
      normalized_title: "thinking fast and slow",
      fetched_at: "2026-04-10T00:00:00Z",
      created_at: "2026-04-10T00:00:00Z"
    )
    result = query.call(title: "Thinking, Fast and Slow")
    expect(result["title"]).to eq("Thinking, Fast and Slow")
  end

  it "normalizes the title before querying" do
    book_repo.save(
      title: "Thinking, Fast and Slow",
      normalized_title: "thinking fast and slow",
      fetched_at: "2026-04-10T00:00:00Z",
      created_at: "2026-04-10T00:00:00Z"
    )
    result = query.call(title: "thinking fast and slow")
    expect(result).not_to be_nil
  end
end
