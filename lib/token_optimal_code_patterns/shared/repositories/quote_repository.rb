# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Repositories
      class QuoteRepository
        def initialize(db: Database.connection)
          @db = db
        end

        def save(book_id:, text:, context:, rank:, created_at:,
                 chapter: nil, page_number: nil)
          @db.execute(
            "INSERT INTO quotes (book_id, text, context, chapter, page_number, rank, created_at) " \
            "VALUES (?, ?, ?, ?, ?, ?, ?)",
            [book_id, text, context, chapter, page_number, rank, created_at]
          )
          find(@db.last_insert_row_id)
        end

        def find(id)
          row = @db.execute("SELECT * FROM quotes WHERE id = ?", [id]).first
          row && Shared::Models::Quote.from_row(row)
        end

        def find_by_book_id(book_id)
          @db.execute("SELECT * FROM quotes WHERE book_id = ? ORDER BY rank", [book_id])
            .map { |row| Shared::Models::Quote.from_row(row) }
        end

        def delete_by_book_id(book_id)
          @db.execute("DELETE FROM quotes WHERE book_id = ?", [book_id])
        end
      end
    end
  end
end
