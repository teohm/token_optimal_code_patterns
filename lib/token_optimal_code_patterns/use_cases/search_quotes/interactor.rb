# frozen_string_literal: true

require_relative "internals/search_query"

module TokenOptimalCodePatterns
  module UseCases
    module SearchQuotes
      class Interactor < Shared::BaseInteractor
        def initialize(keyword: nil, label: nil)
          @keyword = keyword&.strip&.then { _1.empty? ? nil : _1 }
          @label = label&.strip&.then { _1.empty? ? nil : _1 }
        end

        def call
          quotes = Internals::SearchQuery.new.call(keyword: @keyword, label: @label)
          success(value: quotes)
        end
      end
    end
  end
end
