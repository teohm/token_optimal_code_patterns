# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/use_cases/search_quotes/interactor"

RSpec.describe "SearchQuotes feature" do
  let(:interactor) { TOCP::UseCases::SearchQuotes::Interactor }

  # quote search "courage"
  it "returns matching quotes across books by keyword in text or context" do
    book_a = seed_book(title: "Meditations")
    book_b = seed_book(title: "Dune")
    seed_quote(book_id: book_a.id, rank: 1, text: "Courage is the first of human qualities.", labels: ["stoicism"])
    seed_quote(book_id: book_a.id, rank: 2, text: "Unrelated quote.", labels: ["stoicism"])
    seed_quote(book_id: book_b.id, rank: 1, text: "Fear is the mind-killer.", context: "About courage in the face of fear.", labels: ["resilience"])

    result = interactor.call(keyword: "courage")

    expect(result).to be_success
    expect(result.value.length).to eq(2)
    expect(result.value.map(&:text)).to contain_exactly(
      "Courage is the first of human qualities.",
      "Fear is the mind-killer."
    )
    expect(result.value.map(&:book_title)).to contain_exactly("Dune", "Meditations")
  end

  # quote search --label leadership
  it "returns quotes matching a label with full label list preserved" do
    book_a = seed_book(title: "Meditations")
    book_b = seed_book(title: "Dune")
    seed_quote(book_id: book_a.id, rank: 1, labels: ["leadership", "resilience"])
    seed_quote(book_id: book_b.id, rank: 1, labels: ["finance"])

    result = interactor.call(label: "leadership")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
    expect(result.value.first.labels).to include("leadership")
    expect(result.value.first.labels).to include("resilience")
    expect(result.value.first.book_title).to eq("Meditations")
  end

  # quote search --label finance
  it "returns only quotes tagged with the requested label" do
    book_a = seed_book(title: "Rich Dad Poor Dad")
    book_b = seed_book(title: "Meditations")
    seed_quote(book_id: book_a.id, rank: 1, text: "Assets put money in your pocket.", labels: ["finance"])
    seed_quote(book_id: book_a.id, rank: 2, text: "Mind your own business.", labels: ["entrepreneurship"])
    seed_quote(book_id: book_b.id, rank: 1, text: "Be stoic.", labels: ["stoicism"])

    result = interactor.call(label: "finance")

    expect(result).to be_success
    expect(result.value.length).to eq(1)
    expect(result.value.first.text).to eq("Assets put money in your pocket.")
  end

  # No-filter feed mode — returns top quotes from recent books
  it "returns only rank-1 quotes ordered by newest first when called with no filters" do
    old_book = seed_book(title: "Old Book", fetched_at: "2026-01-01T00:00:00Z")
    mid_book = seed_book(title: "Mid Book", fetched_at: "2026-02-01T00:00:00Z")
    new_book = seed_book(title: "New Book", fetched_at: "2026-03-01T00:00:00Z")
    seed_quote(book_id: old_book.id, rank: 1, text: "Old top", created_at: "2026-01-01T00:00:00Z")
    seed_quote(book_id: old_book.id, rank: 2, text: "Old second", created_at: "2026-01-01T00:00:00Z")
    seed_quote(book_id: mid_book.id, rank: 1, text: "Mid top", created_at: "2026-02-01T00:00:00Z")
    seed_quote(book_id: new_book.id, rank: 1, text: "New top", created_at: "2026-03-01T00:00:00Z")
    seed_quote(book_id: new_book.id, rank: 2, text: "New second", created_at: "2026-03-01T00:00:00Z")

    result = interactor.call

    expect(result).to be_success
    expect(result.value.map(&:text)).to eq(["New top", "Mid top", "Old top"])
    expect(result.value.map(&:rank)).to all(eq(1))
  end

  # Feed mode LIMIT — caps at 10 results
  it "limits feed mode to 10 results" do
    12.times do |i|
      ts = "2026-01-#{format("%02d", i + 1)}T00:00:00Z"
      book = seed_book(title: "Book #{format("%02d", i)}", fetched_at: ts)
      seed_quote(book_id: book.id, rank: 1, text: "Top from book #{i}", created_at: ts)
    end

    result = interactor.call

    expect(result).to be_success
    expect(result.value.length).to eq(10)
  end
end
