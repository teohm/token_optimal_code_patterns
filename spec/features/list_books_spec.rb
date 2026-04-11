# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/use_cases/list_books/interactor"

RSpec.describe "ListBooks feature" do
  let(:interactor) { TOCP::UseCases::ListBooks::Interactor }

  # quote books
  it "lists all cached books with their quote counts" do
    book_a = seed_book(title: "Thinking, Fast and Slow", genre: "psychology")
    seed_quote(book_id: book_a.id, rank: 1)
    seed_quote(book_id: book_a.id, rank: 2)
    book_b = seed_book(title: "Meditations", genre: "philosophy")
    seed_quote(book_id: book_b.id, rank: 1)

    result = interactor.call

    expect(result).to be_success
    expect(result.value.length).to eq(2)
    titles = result.value.map(&:title)
    expect(titles).to contain_exactly("Thinking, Fast and Slow", "Meditations")
    tf_listing = result.value.find { |l| l.title == "Thinking, Fast and Slow" }
    expect(tf_listing.quote_count).to eq(2)
    expect(tf_listing.genre).to eq("psychology")
  end

  # quote books --genre philosophy
  it "filters cached books by genre" do
    seed_book(title: "Meditations", genre: "philosophy")
    seed_book(title: "Thinking, Fast and Slow", genre: "psychology")

    result = interactor.call(genre: "philosophy")

    expect(result).to be_success
    expect(result.value.map(&:title)).to contain_exactly("Meditations")
  end

  # quote books --language zh
  it "filters cached books by language" do
    seed_book(title: "道德经", language: "zh")
    seed_book(title: "Meditations", language: "en")

    result = interactor.call(language: "zh")

    expect(result).to be_success
    expect(result.value.map(&:title)).to contain_exactly("道德经")
  end
end
