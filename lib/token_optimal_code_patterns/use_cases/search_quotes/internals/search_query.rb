# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module SearchQuotes
      module Internals
        class SearchQuery
          FEED_LIMIT = 10

          BASE_SQL = <<~SQL.freeze
            SELECT quotes.id, quotes.book_id, quotes.text, quotes.context,
                   quotes.chapter, quotes.page_number, quotes.rank, quotes.created_at,
                   GROUP_CONCAT(labels.name) AS labels,
                   books.title AS book_title
            FROM quotes
            INNER JOIN books ON books.id = quotes.book_id
            LEFT JOIN labels ON labels.quote_id = quotes.id
          SQL

          def initialize(db: Shared::Database.connection)
            @db = db
          end

          def call(keyword:, label:)
            if keyword.nil? && label.nil?
              execute_feed
            else
              execute_filtered(keyword: keyword, label: label)
            end
          end

          private

          def execute_feed
            sql = "#{BASE_SQL} WHERE quotes.rank = 1 " \
                  "GROUP BY quotes.id ORDER BY quotes.created_at DESC LIMIT #{FEED_LIMIT}"
            rows_to_models(@db.execute(sql))
          end

          def execute_filtered(keyword:, label:)
            conditions, params = build_where(keyword, label)
            sql = "#{BASE_SQL} WHERE #{conditions.join(" AND ")} " \
                  "GROUP BY quotes.id ORDER BY books.title ASC, quotes.rank ASC"
            rows_to_models(@db.execute(sql, params))
          end

          def build_where(keyword, label)
            conditions = []
            params = []

            if keyword
              # LOWER() on both sides for case-insensitive matching.
              # SQLite's LOWER() is ASCII-only; non-ASCII characters pass through unchanged,
              # which is acceptable for v1 (CJK has no case, and edge cases like Turkish İ
              # are out of scope).
              pattern = "%#{escape_like(keyword)}%"
              conditions << "(LOWER(quotes.text) LIKE LOWER(?) ESCAPE '\\' OR " \
                            "LOWER(quotes.context) LIKE LOWER(?) ESCAPE '\\')"
              params << pattern << pattern
            end

            if label
              # Subquery pattern — do NOT use `WHERE labels.name = ?` on the outer JOIN.
              # Filtering on the outer JOIN restricts which rows GROUP_CONCAT sees, so a
              # quote tagged ["resilience", "leadership"] filtered by "resilience" would
              # return `labels: ["resilience"]` instead of the full list. The subquery
              # restricts *which quotes* are returned while the outer JOIN still aggregates
              # all of each returned quote's labels.
              conditions << "quotes.id IN (SELECT quote_id FROM labels WHERE name = ?)"
              params << label
            end

            [conditions, params]
          end

          def escape_like(str)
            str.gsub(/([\\%_])/) { "\\#{_1}" }
          end

          def rows_to_models(rows)
            rows.map { |row| Shared::Models::SearchResult.from_row(row) }
          end
        end
      end
    end
  end
end
