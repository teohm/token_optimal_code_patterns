# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module FetchQuotes
      module Internals
        class BookExistsQuery
          def initialize(book_repo: Shared::Repositories::BookRepository.new)
            @book_repo = book_repo
          end

          def call(title:)
            normalized = Shared::TitleNormalizer.normalize(title)
            @book_repo.find_by_normalized_title(normalized)
          end
        end
      end
    end
  end
end
