# frozen_string_literal: true

RSpec.describe TokenOptimalCodePatterns::Shared::BaseInteractor do
  describe ".call" do
    it "raises NotImplementedError when #call is not overridden" do
      expect { described_class.call }.to raise_error(NotImplementedError)
    end

    it "delegates keyword arguments to the constructor" do
      interactor_class = Class.new(described_class) do
        def initialize(name:)
          @name = name
        end

        def call
          success(value: "Hello, #{@name}")
        end
      end

      result = interactor_class.call(name: "World")
      expect(result.value).to eq("Hello, World")
    end
  end

  describe "#success" do
    it "returns a Result::Success" do
      interactor_class = Class.new(described_class) do
        def call
          success(value: 42)
        end
      end

      result = interactor_class.call
      expect(result).to be_success
      expect(result.value).to eq(42)
    end
  end

  describe "#failure" do
    it "returns a Result::Failure with a DomainError" do
      error_class = Class.new(TokenOptimalCodePatterns::Shared::DomainError)

      interactor_class = Class.new(described_class) do
        define_method(:call) do
          failure(error: error_class.new("something failed"))
        end
      end

      result = interactor_class.call
      expect(result).to be_failure
      expect(result.error.message).to eq("something failed")
    end

    it "raises ArgumentError if error is not a DomainError" do
      interactor_class = Class.new(described_class) do
        def call
          failure(error: "not a domain error")
        end
      end

      expect { interactor_class.call }.to raise_error(ArgumentError, /expected a DomainError/)
    end
  end
end
