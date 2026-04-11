# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/use_cases/view_quotes/interactor"

RSpec.describe "ViewQuotes feature" do
  let(:interactor) { TOCP::UseCases::ViewQuotes::Interactor }

  # quote view "Thinking, Fast and Slow"
  it "returns all cached quotes for a book" do
    book = seed_book(title: "Thinking, Fast and Slow")
    seed_quote(book_id: book.id, rank: 1, text: "Nothing in life is as important as you think.", labels: ["cognition"])
    seed_quote(book_id: book.id, rank: 2, text: "Intuition is nothing more than recognition.", labels: ["cognition", "resilience"])

    result = interactor.call(title: "Thinking, Fast and Slow")

    expect(result).to be_success
    expect(result.value.length).to eq(2)
    expect(result.value.map(&:rank)).to eq([1, 2])
    expect(result.value.map(&:text)).to include("Nothing in life is as important as you think.")
  end

  # quote view "Thinking, Fast and Slow" --rank 1
  it "returns only the quote at the requested rank" do
    book = seed_book(title: "Thinking, Fast and Slow")
    seed_quote(book_id: book.id, rank: 1, text: "Top quote")
    seed_quote(book_id: book.id, rank: 2, text: "Second quote")

    result = interactor.call(title: "Thinking, Fast and Slow", rank: 1)

    expect(result).to be_success
    expect(result.value.length).to eq(1)
    expect(result.value.first.rank).to eq(1)
    expect(result.value.first.text).to eq("Top quote")
  end

  # quote view "Thinking, Fast and Slow" --label resilience
  it "returns only quotes matching the requested label" do
    book = seed_book(title: "Thinking, Fast and Slow")
    seed_quote(book_id: book.id, rank: 1, labels: ["cognition"])
    seed_quote(book_id: book.id, rank: 2, labels: ["resilience"])
    seed_quote(book_id: book.id, rank: 3, labels: ["resilience", "finance"])

    result = interactor.call(title: "Thinking, Fast and Slow", label: "resilience")

    expect(result).to be_success
    expect(result.value.map(&:rank)).to eq([2, 3])
    expect(result.value).to all(satisfy { |q| q.labels.include?("resilience") })
  end

  # BookNotFound — book not in cache
  it "returns BookNotFound when the book has not been fetched" do
    result = interactor.call(title: "Not In Cache")

    expect(result).to be_failure
    expect(result.error).to be_a(TOCP::UseCases::ViewQuotes::BookNotFound)
  end
end
