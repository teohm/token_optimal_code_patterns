# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module ListBooks
      module Internals
        class BookQuery
          BASE_SQL = <<~SQL.freeze
            SELECT books.id, books.title, books.normalized_title, books.author,
                   books.language, books.genre, books.published_year, books.summary,
                   books.fetched_at, books.created_at,
                   COUNT(quotes.id) AS quote_count
            FROM books
            LEFT JOIN quotes ON quotes.book_id = books.id
          SQL

          GROUP_AND_ORDER = "GROUP BY books.id ORDER BY books.fetched_at DESC"

          def initialize(db: Shared::Database.connection)
            @db = db
          end

          def call(genre:, language:)
            where_clause, params = build_where(genre, language)
            sql = [BASE_SQL, where_clause, GROUP_AND_ORDER].compact.join(" ")
            @db.execute(sql, params).map { |row| Shared::Models::BookListing.from_row(row) }
          end

          private

          def build_where(genre, language)
            conditions = []
            params = []
            if genre
              conditions << "books.genre = ?"
              params << genre
            end
            if language
              conditions << "books.language = ?"
              params << language
            end
            return [nil, []] if conditions.empty?

            ["WHERE " + conditions.join(" AND "), params]
          end
        end
      end
    end
  end
end
