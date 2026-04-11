# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/use_cases/fetch_quotes/interactor"

RSpec.describe "FetchQuotes feature" do
  let(:interactor) { TOCP::UseCases::FetchQuotes::Interactor }

  # quote fetch "Thinking, Fast and Slow" --count 7
  it "fetches and caches quotes for an English book" do
    stub_ai_client_response(default_ai_response(title: "Thinking, Fast and Slow", count: 7))

    result = interactor.call(title: "Thinking, Fast and Slow", count: 7)

    expect(result).to be_success
    expect(result.value[:quote_count]).to eq(7)
    expect(result.value[:book].author).to eq("Test Author")
    expect(result.value[:book].language).to eq("en")
  end

  # quote fetch "道德经" --count 5 --language zh
  it "fetches and caches quotes for a Chinese book with explicit language" do
    stub_ai_client_response(default_ai_response(title: "道德经", count: 5, language: "zh"))

    result = interactor.call(title: "道德经", count: 5, language: "zh")

    expect(result).to be_success
    expect(result.value[:quote_count]).to eq(5)
    expect(result.value[:book].language).to eq("zh")
  end

  # quote fetch "Any Book" --count 0  (InvalidQuoteCount)
  it "returns InvalidQuoteCount when count is out of range" do
    result = interactor.call(title: "Any Book", count: 0)

    expect(result).to be_failure
    expect(result.error).to be_a(TOCP::UseCases::FetchQuotes::InvalidQuoteCount)
    expect(result.error.details[:min]).to eq(1)
    expect(result.error.details[:max]).to eq(20)
  end

  # quote fetch "Thinking, Fast and Slow" --count 3  (BookAlreadyFetched — second call)
  it "returns BookAlreadyFetched when the book is already in cache" do
    stub_ai_client_response(default_ai_response(title: "Thinking, Fast and Slow", count: 3))
    interactor.call(title: "Thinking, Fast and Slow", count: 3)

    result = interactor.call(title: "Thinking, Fast and Slow", count: 3)

    expect(result).to be_failure
    expect(result.error).to be_a(TOCP::UseCases::FetchQuotes::BookAlreadyFetched)
    expect(result.error.details[:fetched_at]).not_to be_nil
  end

  # quote fetch "Gibberish Title" --count 3  (BookNotRecognized)
  it "returns BookNotRecognized when the AI cannot identify the book" do
    stub_ai_client_response({ "book" => {}, "quotes" => [] })

    result = interactor.call(title: "Gibberish Title xyzzy", count: 3)

    expect(result).to be_failure
    expect(result.error).to be_a(TOCP::UseCases::FetchQuotes::BookNotRecognized)
  end

  # quote fetch "Thinking, Fast and Slow" --count 3  (AIServiceUnavailable)
  it "returns AIServiceUnavailable when the AI client returns nil" do
    stub_ai_client_response(nil)

    result = interactor.call(title: "Thinking, Fast and Slow", count: 3)

    expect(result).to be_failure
    expect(result.error).to be_a(TOCP::UseCases::FetchQuotes::AIServiceUnavailable)
  end
end
