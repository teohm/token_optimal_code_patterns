# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/models/quote"

RSpec.describe TokenOptimalCodePatterns::Shared::Models::Quote do
  let(:row) do
    {
      "id" => 42,
      "book_id" => 1,
      "text" => "You have power over your mind.",
      "context" => "Book IV.",
      "chapter" => "IV",
      "page_number" => 12,
      "rank" => 1,
      "created_at" => "2026-04-10T00:00:00Z"
    }
  end

  describe ".from_row" do
    it "hydrates from a string-keyed DB row" do
      quote = described_class.from_row(row)
      expect(quote.id).to eq(42)
      expect(quote.book_id).to eq(1)
      expect(quote.text).to eq("You have power over your mind.")
      expect(quote.rank).to eq(1)
    end
  end

  describe "#with" do
    it "returns a new instance with updated fields" do
      quote = described_class.from_row(row)
      updated = quote.with(rank: 2)
      expect(updated.rank).to eq(2)
      expect(quote.rank).to eq(1)
    end
  end

  describe "immutability" do
    it "is frozen" do
      expect(described_class.from_row(row)).to be_frozen
    end
  end
end
