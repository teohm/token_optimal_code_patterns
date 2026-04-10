# frozen_string_literal: true

require "spec_helper"
require "token_optimal_code_patterns/shared/gateways/ai_client"

RSpec.describe TokenOptimalCodePatterns::Shared::Gateways::AiClient do
  let(:prompt) { "Book: \"Meditations\"\nNumber of quotes: 2" }
  let(:system) { "You are a literary expert. Respond in JSON." }
  let(:json_payload) { { "book" => { "author" => "Marcus Aurelius" }, "quotes" => [] } }

  describe "#complete with :ollama backend" do
    subject(:client) { described_class.new(backend: :ollama) }

    it "parses the JSON response from Ollama" do
      ollama_response = { "response" => json_payload.to_json }.to_json
      mock_http_response = instance_double(Net::HTTPSuccess, body: ollama_response)
      allow(mock_http_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(mock_http_response)

      result = client.complete(prompt: prompt, system: system)
      expect(result["book"]["author"]).to eq("Marcus Aurelius")
    end

    it "returns nil when HTTP request fails" do
      mock_http_response = instance_double(Net::HTTPServerError)
      allow(mock_http_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(false)
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(mock_http_response)

      expect(client.complete(prompt: prompt, system: system)).to be_nil
    end

    it "returns nil on network error" do
      allow_any_instance_of(Net::HTTP).to receive(:request).and_raise(Errno::ECONNREFUSED)

      expect(client.complete(prompt: prompt, system: system)).to be_nil
    end
  end

  describe "#complete with :anthropic backend" do
    subject(:client) { described_class.new(backend: :anthropic) }

    before { allow(ENV).to receive(:fetch).with("ANTHROPIC_API_KEY").and_return("test-key") }

    it "parses the JSON response from Anthropic" do
      anthropic_response = {
        "content" => [{ "text" => json_payload.to_json }]
      }.to_json
      mock_http_response = instance_double(Net::HTTPSuccess, body: anthropic_response)
      allow(mock_http_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow_any_instance_of(Net::HTTP).to receive(:request) do |_http, request|
        expect(request["x-api-key"]).to eq("test-key")
        expect(request["anthropic-version"]).to eq("2023-06-01")
        mock_http_response
      end

      result = client.complete(prompt: prompt, system: system)
      expect(result["book"]["author"]).to eq("Marcus Aurelius")
    end

    it "returns nil when HTTP request fails" do
      mock_http_response = instance_double(Net::HTTPServerError)
      allow(mock_http_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(false)
      allow_any_instance_of(Net::HTTP).to receive(:request).and_return(mock_http_response)

      expect(client.complete(prompt: prompt, system: system)).to be_nil
    end
  end
end
