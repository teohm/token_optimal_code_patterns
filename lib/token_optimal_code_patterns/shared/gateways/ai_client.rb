# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module TokenOptimalCodePatterns
  module Shared
    module Gateways
      class AiClient
        OLLAMA_URL = "http://localhost:11434/api/generate"
        OLLAMA_MODEL = "llama3"
        ANTHROPIC_URL = "https://api.anthropic.com/v1/messages"
        ANTHROPIC_MODEL = "claude-sonnet-4-20250514"

        # Default backend is :ollama (local, free). There is NO auto-detection from
        # ENV["ANTHROPIC_API_KEY"] — using the Anthropic backend requires explicit
        # `backend: :anthropic`. This is intentional: zero risk of accidental API charges
        # during development or test runs.
        def initialize(backend: :ollama)
          @backend = backend
        end

        def complete(prompt:, system:)
          case @backend
          when :ollama then ollama_complete(prompt: prompt, system: system)
          when :anthropic then anthropic_complete(prompt: prompt, system: system)
          end
        rescue StandardError
          nil
        end

        private

        def ollama_complete(prompt:, system:)
          body = { model: OLLAMA_MODEL, prompt: prompt, system: system, format: "json", stream: false }
          response = post(OLLAMA_URL, body: body, headers: { "Content-Type" => "application/json" })
          return nil unless response

          JSON.parse(JSON.parse(response)["response"])
        end

        def anthropic_complete(prompt:, system:)
          api_key = ENV.fetch("ANTHROPIC_API_KEY")
          body = {
            model: ANTHROPIC_MODEL,
            max_tokens: 4096,
            system: system,
            messages: [{ role: "user", content: prompt }]
          }
          headers = {
            "Content-Type" => "application/json",
            "x-api-key" => api_key,
            "anthropic-version" => "2023-06-01"
          }
          response = post(ANTHROPIC_URL, body: body, headers: headers)
          return nil unless response

          JSON.parse(JSON.parse(response).dig("content", 0, "text"))
        end

        def post(url, body:, headers:)
          uri = URI.parse(url)
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = uri.scheme == "https"
          http.read_timeout = 120

          request = Net::HTTP::Post.new(uri.path)
          headers.each { |k, v| request[k] = v }
          request.body = body.to_json

          response = http.request(request)
          return nil unless response.is_a?(Net::HTTPSuccess)

          response.body
        end
      end
    end
  end
end
