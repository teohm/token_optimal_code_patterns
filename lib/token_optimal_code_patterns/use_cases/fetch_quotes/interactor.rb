# frozen_string_literal: true

require_relative "errors"
require_relative "internals/book_exists_query"
require_relative "internals/quote_fetch_gateway"
require_relative "internals/fetch_operation"

module TokenOptimalCodePatterns
  module UseCases
    module FetchQuotes
      class Interactor < Shared::BaseInteractor
        VALID_COUNT_RANGE = (1..20)

        def initialize(title:, count: 5, language: nil)
          @title = title
          @count = count
          @language = language
        end

        def call
          return invalid_count_error unless VALID_COUNT_RANGE.include?(@count)

          existing = Internals::BookExistsQuery.new.call(title: @title)
          return book_already_fetched_error(existing) if existing

          ai_response = Internals::QuoteFetchGateway.new.fetch(title: @title, count: @count, language: @language)
          return failure(error: AIServiceUnavailable.new("AI service is unavailable")) unless ai_response

          unless ai_response["quotes"]&.any?
            return failure(error: BookNotRecognized.new("Book not recognized: \"#{@title}\""))
          end

          book = Internals::FetchOperation.new.call(title: @title, ai_response: ai_response)
          success(value: { book: book, quote_count: ai_response["quotes"].length })
        end

        private

        def invalid_count_error
          failure(error: InvalidQuoteCount.new(
            "Quote count must be between 1 and 20, got #{@count}",
            details: { min: 1, max: 20, given: @count }
          ))
        end

        def book_already_fetched_error(book)
          failure(error: BookAlreadyFetched.new(
            "\"#{@title}\" is already cached. Use refresh to re-fetch.",
            details: { fetched_at: book["fetched_at"] }
          ))
        end
      end
    end
  end
end
