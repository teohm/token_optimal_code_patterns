# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/gateways/ai_client"
require "token_optimal_code_patterns/use_cases/fetch_quotes/internals/quote_fetch_gateway"

RSpec.describe TokenOptimalCodePatterns::UseCases::FetchQuotes::Internals::QuoteFetchGateway do
  let(:ai_response) do
    {
      "book" => { "author" => "Marcus Aurelius", "language" => "en", "genre" => "philosophy",
                  "published_year" => 180, "summary" => "Stoic philosophy." },
      "quotes" => [
        { "text" => "You have power over your mind.", "context" => "Stoic principle.",
          "chapter" => "Book 6", "labels" => ["stoicism", "mindset"], "page_number" => nil }
      ]
    }
  end

  let(:client) { instance_double(TokenOptimalCodePatterns::Shared::Gateways::AiClient) }
  subject(:gateway) { described_class.new(client: client) }

  describe "#fetch" do
    it "returns structured response on success" do
      allow(client).to receive(:complete).and_return(ai_response)
      result = gateway.fetch(title: "Meditations", count: 1)
      expect(result["book"]["author"]).to eq("Marcus Aurelius")
      expect(result["quotes"].length).to eq(1)
    end

    it "includes language in the prompt when provided" do
      allow(client).to receive(:complete) do |args|
        expect(args[:prompt]).to include("language: zh")
        ai_response
      end
      gateway.fetch(title: "道德经", count: 3, language: "zh")
    end

    it "includes title and count in the prompt" do
      allow(client).to receive(:complete) do |args|
        expect(args[:prompt]).to include("Meditations")
        expect(args[:prompt]).to include("5")
        ai_response
      end
      gateway.fetch(title: "Meditations", count: 5)
    end

    it "returns nil when client returns nil" do
      allow(client).to receive(:complete).and_return(nil)
      expect(gateway.fetch(title: "Meditations", count: 1)).to be_nil
    end

    it "passes through a response with empty quotes (BookNotRecognized is the interactor's concern)" do
      empty_response = { "book" => {}, "quotes" => [] }
      allow(client).to receive(:complete).and_return(empty_response)
      expect(gateway.fetch(title: "Meditations", count: 1)).to eq(empty_response)
    end
  end
end
