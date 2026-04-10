# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/models/book"
require "token_optimal_code_patterns/shared/models/book_listing"

RSpec.describe TokenOptimalCodePatterns::Shared::Models::BookListing do
  let(:row) do
    {
      "id" => 1,
      "title" => "Meditations",
      "normalized_title" => "meditations",
      "author" => "Marcus Aurelius",
      "language" => "en",
      "genre" => "philosophy",
      "published_year" => 180,
      "summary" => "Stoic reflections.",
      "fetched_at" => "2026-04-10T00:00:00Z",
      "created_at" => "2026-04-10T00:00:00Z",
      "quote_count" => 5
    }
  end

  describe "members" do
    it "inherits all Book members plus quote_count" do
      expect(described_class.members).to eq(
        TokenOptimalCodePatterns::Shared::Models::Book.members + [:quote_count]
      )
    end
  end

  describe ".from_row" do
    it "hydrates Book fields plus quote_count from an aggregated row" do
      listing = described_class.from_row(row)
      expect(listing.title).to eq("Meditations")
      expect(listing.genre).to eq("philosophy")
      expect(listing.quote_count).to eq(5)
    end

    it "handles zero quote_count" do
      listing = described_class.from_row(row.merge("quote_count" => 0))
      expect(listing.quote_count).to eq(0)
    end
  end

  describe "immutability" do
    it "is frozen" do
      expect(described_class.from_row(row)).to be_frozen
    end
  end
end
