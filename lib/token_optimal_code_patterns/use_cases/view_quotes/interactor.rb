# frozen_string_literal: true

require_relative "errors"
require_relative "internals/quote_query"

module TokenOptimalCodePatterns
  module UseCases
    module ViewQuotes
      class Interactor < Shared::BaseInteractor
        def initialize(title:, rank: nil, label: nil)
          @title = title
          @rank = rank
          @label = label
        end

        def call
          normalized = Shared::TitleNormalizer.normalize(@title)
          book = Shared::Repositories::BookRepository.new.find_by_normalized_title(normalized)
          return failure(error: BookNotFound.new("Book not found in cache: \"#{@title}\"")) unless book

          quotes = Internals::QuoteQuery.new.call(book_id: book.id, rank: @rank, label: @label)
          success(value: quotes)
        end
      end
    end
  end
end
