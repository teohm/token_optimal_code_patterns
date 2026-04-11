# frozen_string_literal: true

module TokenOptimalCodePatterns
  module UseCases
    module ViewQuotes
      module Internals
        class QuoteQuery
          BASE_SQL = <<~SQL.freeze
            SELECT quotes.id, quotes.book_id, quotes.text, quotes.context,
                   quotes.chapter, quotes.page_number, quotes.rank, quotes.created_at,
                   GROUP_CONCAT(labels.name) AS labels
            FROM quotes
            LEFT JOIN labels ON labels.quote_id = quotes.id
          SQL

          GROUP_AND_ORDER = "GROUP BY quotes.id ORDER BY quotes.rank ASC"

          def initialize(db: Shared::Database.connection)
            @db = db
          end

          def call(book_id:, rank:, label:)
            conditions = ["quotes.book_id = ?"]
            params = [book_id]

            rank_conditions(rank).each do |clause, value|
              conditions << clause
              params << value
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

            sql = "#{BASE_SQL} WHERE #{conditions.join(" AND ")} #{GROUP_AND_ORDER}"
            @db.execute(sql, params).map { |row| Shared::Models::QuoteWithLabels.from_row(row) }
          end

          private

          def rank_conditions(rank)
            case rank
            when nil then []
            when Integer then [["quotes.rank = ?", rank]]
            when Range
              conds = []
              conds << ["quotes.rank >= ?", rank.begin] if rank.begin
              if rank.end
                op = rank.exclude_end? ? "<" : "<="
                conds << ["quotes.rank #{op} ?", rank.end]
              end
              conds
            else
              raise ArgumentError, "rank must be Integer, Range, or nil (got #{rank.class})"
            end
          end
        end
      end
    end
  end
end
