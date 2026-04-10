# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/models/book"

RSpec.describe TokenOptimalCodePatterns::Shared::Models::Book do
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
      "created_at" => "2026-04-10T00:00:00Z"
    }
  end

  describe "construction" do
    it "builds from keyword args" do
      book = described_class.new(**row.transform_keys(&:to_sym))
      expect(book.title).to eq("Meditations")
      expect(book.id).to eq(1)
    end

    it "is immutable" do
      book = described_class.new(**row.transform_keys(&:to_sym))
      expect(book).to be_frozen
    end
  end

  describe ".from_row" do
    it "hydrates from a string-keyed DB row" do
      book = described_class.from_row(row)
      expect(book.title).to eq("Meditations")
      expect(book.author).to eq("Marcus Aurelius")
      expect(book.published_year).to eq(180)
    end

    it "round-trips through attribute access" do
      book = described_class.from_row(row)
      expect(book.normalized_title).to eq("meditations")
      expect(book.fetched_at).to eq("2026-04-10T00:00:00Z")
    end
  end

  describe "#with" do
    it "returns a new instance with updated fields" do
      book = described_class.from_row(row)
      updated = book.with(title: "Meditations (new translation)")
      expect(updated.title).to eq("Meditations (new translation)")
      expect(book.title).to eq("Meditations")
    end
  end

  describe "members" do
    it "rejects unknown keys" do
      expect {
        described_class.new(**row.transform_keys(&:to_sym).merge(unknown: "x"))
      }.to raise_error(ArgumentError)
    end
  end
end
