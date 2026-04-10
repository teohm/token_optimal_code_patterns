# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/title_normalizer"

RSpec.describe TokenOptimalCodePatterns::Shared::TitleNormalizer do
  describe ".normalize" do
    it "lowercases and strips punctuation" do
      expect(described_class.normalize("Thinking, Fast and Slow")).to eq("thinking fast and slow")
    end

    it "collapses multiple spaces" do
      expect(described_class.normalize("The   Great  Gatsby")).to eq("the great gatsby")
    end

    it "strips leading and trailing whitespace" do
      expect(described_class.normalize("  Clean Code  ")).to eq("clean code")
    end

    it "is idempotent on already-normalized input" do
      expect(described_class.normalize("thinking fast and slow")).to eq("thinking fast and slow")
    end

    it "preserves CJK characters" do
      expect(described_class.normalize("道德经")).to eq("道德经")
    end

    it "strips colons and hyphens" do
      expect(described_class.normalize("Deep Work: Rules for Focused Success")).to eq("deep work rules for focused success")
    end

    it "strips apostrophes" do
      expect(described_class.normalize("Man's Search for Meaning")).to eq("mans search for meaning")
    end

    it "handles empty string" do
      expect(described_class.normalize("")).to eq("")
    end
  end
end
