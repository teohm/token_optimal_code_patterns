# frozen_string_literal: true

require_relative "../lib/churn_complexity"

RSpec.describe Metrics::ChurnComplexity do
  describe ".compute" do
    it "classifies files into quadrants using median-based thresholds" do
      analyzer = described_class.new(path: ".")

      allow(analyzer).to receive(:churn_counts).and_return({
        "lib/a.rb" => 10,
        "lib/b.rb" => 1,
        "lib/c.rb" => 8,
        "lib/d.rb" => 2
      })

      allow(Dir).to receive(:glob).and_return(
        ["./lib/a.rb", "./lib/b.rb", "./lib/c.rb", "./lib/d.rb"]
      )

      allow(analyzer).to receive(:count_loc).and_return(50, 10, 15, 60)

      result = analyzer.compute

      files_by_name = result[:files].each_with_object({}) { |f, h| h[f[:file]] = f }

      expect(files_by_name["lib/a.rb"][:quadrant]).to eq(:refactor)   # high churn, high loc
      expect(files_by_name["lib/b.rb"][:quadrant]).to eq(:safe)       # low churn, low loc
      expect(files_by_name["lib/c.rb"][:quadrant]).to eq(:fine)       # high churn, low loc
      expect(files_by_name["lib/d.rb"][:quadrant]).to eq(:tolerable)  # low churn, high loc
    end

    it "returns empty results when no files exist" do
      analyzer = described_class.new(path: "/nonexistent")
      allow(Dir).to receive(:glob).and_return([])
      allow(analyzer).to receive(:churn_counts).and_return({})

      result = analyzer.compute

      expect(result[:files]).to be_empty
      expect(result[:summary].values.sum).to eq(0)
    end

    context "against real project" do
      it "produces a snapshot of lib/ files" do
        result = described_class.compute(path: ".")

        expect(result[:files]).not_to be_empty
        expect(result[:summary]).to have_key(:safe)
        expect(result[:summary]).to have_key(:refactor)

        result[:files].each do |f|
          expect(f).to have_key(:file)
          expect(f).to have_key(:churn)
          expect(f).to have_key(:loc)
          expect(f).to have_key(:quadrant)
        end
      end
    end
  end
end
