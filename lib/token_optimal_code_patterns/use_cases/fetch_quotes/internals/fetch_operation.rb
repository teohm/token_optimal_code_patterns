# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module FetchQuotes
      module Internals
        class FetchOperation
          def initialize(
            book_repo: Shared::Repositories::BookRepository.new,
            quote_repo: Shared::Repositories::QuoteRepository.new,
            label_repo: Shared::Repositories::LabelRepository.new
          )
            @book_repo = book_repo
            @quote_repo = quote_repo
            @label_repo = label_repo
          end

          def call(title:, ai_response:)
            now = Time.now.utc.strftime("%Y-%m-%dT%H:%M:%SZ")
            book_data = ai_response["book"] || {}

            Shared::Database.connection.transaction do
              book = @book_repo.save(
                title: title,
                normalized_title: Shared::TitleNormalizer.normalize(title),
                author: book_data["author"],
                language: book_data["language"],
                genre: book_data["genre"],
                published_year: book_data["published_year"],
                summary: book_data["summary"],
                fetched_at: now,
                created_at: now
              )

              ai_response["quotes"].each_with_index do |quote_data, index|
                quote = @quote_repo.save(
                  book_id: book["id"],
                  text: quote_data["text"],
                  context: quote_data["context"],
                  chapter: quote_data["chapter"],
                  page_number: quote_data["page_number"],
                  rank: index + 1,
                  created_at: now
                )

                Array(quote_data["labels"]).each do |label_name|
                  @label_repo.save(quote_id: quote["id"], name: label_name)
                end
              end

              book
            end
          end
        end
      end
    end
  end
end
