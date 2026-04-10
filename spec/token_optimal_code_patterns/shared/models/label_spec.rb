# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/models/label"

RSpec.describe TokenOptimalCodePatterns::Shared::Models::Label do
  let(:row) do
    { "id" => 7, "quote_id" => 42, "name" => "stoicism" }
  end

  describe ".from_row" do
    it "hydrates from a string-keyed DB row" do
      label = described_class.from_row(row)
      expect(label.id).to eq(7)
      expect(label.quote_id).to eq(42)
      expect(label.name).to eq("stoicism")
    end
  end

  describe "immutability" do
    it "is frozen" do
      expect(described_class.from_row(row)).to be_frozen
    end
  end
end
