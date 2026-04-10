# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module FetchQuotes
      module Internals
        class QuoteFetchGateway
          SYSTEM_PROMPT = "You are a literary expert. Extract the most popular and widely-cited " \
                          "quotes from books. For each quote, provide context explaining the " \
                          "author's intent to prevent misinterpretation. Respond in JSON."

          def initialize(client: Shared::Gateways::AiClient.new)
            @client = client
          end

          def fetch(title:, count:, language: nil)
            prompt = build_prompt(title: title, count: count, language: language)
            @client.complete(prompt: prompt, system: SYSTEM_PROMPT)
          end

          private

          def build_prompt(title:, count:, language:)
            lang_note = language ? " (language: #{language})" : ""
            <<~PROMPT
              Book: "#{title}"#{lang_note}
              Number of quotes: #{count}

              For this book, provide:
              1. Book metadata: author, language, genre, published_year, summary (1 paragraph)
              2. The top #{count} most popular/widely-cited quotes, ranked by popularity

              For each quote provide:
              - text: the exact quote
              - context: 2-3 sentences explaining what the author meant and the surrounding context
              - chapter: which chapter/section (if identifiable, otherwise null)
              - labels: 1-3 one-word labels categorizing the quote (e.g., "cognition", "leadership", "finance", "resilience")
              - page_number: approximate page number (if known, otherwise null)

              Respond as JSON:
              {
                "book": { "author": "...", "language": "en", "genre": "...", "published_year": null, "summary": "..." },
                "quotes": [{ "text": "...", "context": "...", "chapter": null, "labels": ["..."], "page_number": null }]
              }
            PROMPT
          end

        end
      end
    end
  end
end
