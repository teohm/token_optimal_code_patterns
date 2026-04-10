# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Repositories
      class LabelRepository
        def initialize(db: Database.connection)
          @db = db
        end

        def save(quote_id:, name:)
          @db.execute(
            "INSERT OR IGNORE INTO labels (quote_id, name) VALUES (?, ?)",
            [quote_id, name]
          )
        end

        def find_by_quote_id(quote_id)
          @db.execute("SELECT * FROM labels WHERE quote_id = ?", [quote_id])
            .map { |row| Shared::Models::Label.from_row(row) }
        end

        def delete_by_quote_id(quote_id)
          @db.execute("DELETE FROM labels WHERE quote_id = ?", [quote_id])
        end
      end
    end
  end
end
