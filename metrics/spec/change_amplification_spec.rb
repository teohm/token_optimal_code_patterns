# frozen_string_literal: true

require_relative "../lib/change_amplification"

RSpec.describe Metrics::ChangeAmplification do
  describe ".compute" do
    it "returns files modified and CAF from git diff" do
      # Use known commits from this repo
      commits = `git log --oneline -5`.strip.split("\n")
      skip "Need at least 2 commits" if commits.length < 2

      latest = `git rev-parse HEAD`.strip
      previous = `git rev-parse HEAD~1`.strip

      result = described_class.compute(before_ref: previous, after_ref: latest)

      expect(result[:files_modified]).to be_an(Array)
      expect(result[:files_modified]).not_to be_empty
      expect(result[:caf]).to eq(result[:files_modified].length)
    end

    it "divides by change_units" do
      allow_any_instance_of(described_class).to receive(:`).and_return("a.rb\nb.rb\nc.rb\nd.rb\n")

      result = described_class.compute(before_ref: "abc", after_ref: "def", change_units: 2)

      expect(result[:files_modified]).to eq(%w[a.rb b.rb c.rb d.rb])
      expect(result[:caf]).to eq(2)
    end

    it "handles no changes" do
      # Compare a commit to itself
      sha = `git rev-parse HEAD`.strip

      result = described_class.compute(before_ref: sha, after_ref: sha)

      expect(result[:files_modified]).to be_empty
      expect(result[:caf]).to eq(0)
    end
  end
end
