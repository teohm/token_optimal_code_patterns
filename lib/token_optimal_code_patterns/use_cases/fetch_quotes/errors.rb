# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module FetchQuotes
      class BookAlreadyFetched < Shared::DomainError; end
      class BookNotRecognized < Shared::DomainError; end
      class InvalidQuoteCount < Shared::DomainError; end
      class AIServiceUnavailable < Shared::DomainError; end
    end
  end
end
