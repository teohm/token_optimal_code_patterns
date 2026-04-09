# frozen_string_literal: true

RSpec.describe TokenOptimalCodePatterns::Shared::DomainError do
  it "carries a message" do
    error = described_class.new("Something went wrong")
    expect(error.message).to eq("Something went wrong")
  end

  it "has nil details by default" do
    error = described_class.new("fail")
    expect(error.details).to be_nil
  end

  it "carries structured details" do
    error = described_class.new("Validation failed", details: { quantity: "must be positive" })
    expect(error.details).to eq({ quantity: "must be positive" })
  end

  it "is frozen" do
    error = described_class.new("fail")
    expect(error).to be_frozen
  end

  it "supports subclassing" do
    custom_error_class = Class.new(described_class)
    error = custom_error_class.new("custom error")
    expect(error).to be_a(described_class)
    expect(error.message).to eq("custom error")
  end
end
