# frozen_string_literal: true

require_relative "internals/book_query"

module TokenOptimalCodePatterns
  module UseCases
    module ListBooks
      class Interactor < Shared::BaseInteractor
        def initialize(genre: nil, language: nil)
          @genre = genre
          @language = language
        end

        def call
          listings = Internals::BookQuery.new.call(genre: @genre, language: @language)
          success(value: listings)
        end
      end
    end
  end
end
