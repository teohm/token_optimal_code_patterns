# frozen_string_literal: true

RSpec.describe TokenOptimalCodePatterns::Shared::Result do
  describe TokenOptimalCodePatterns::Shared::Result::Success do
    subject(:result) { described_class.new(value: "order_123") }

    it "is a success" do
      expect(result).to be_success
    end

    it "is not a failure" do
      expect(result).not_to be_failure
    end

    it "exposes the value" do
      expect(result.value).to eq("order_123")
    end

    it "is frozen" do
      expect(result).to be_frozen
    end

    it "accepts nil as value" do
      result = described_class.new(value: nil)
      expect(result.value).to be_nil
      expect(result).to be_success
    end
  end

  describe TokenOptimalCodePatterns::Shared::Result::Failure do
    let(:error) { double("DomainError") }

    subject(:result) { described_class.new(error: error) }

    it "is a failure" do
      expect(result).to be_failure
    end

    it "is not a success" do
      expect(result).not_to be_success
    end

    it "exposes the error" do
      expect(result.error).to eq(error)
    end

    it "is frozen" do
      expect(result).to be_frozen
    end
  end
end
