# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Repositories
      class BookRepository
        def initialize(db: Database.connection)
          @db = db
        end

        def save(title:, normalized_title:, fetched_at:, created_at:,
                 author: nil, language: nil, genre: nil, published_year: nil, summary: nil)
          @db.execute(
            "INSERT INTO books (title, normalized_title, author, language, genre, " \
            "published_year, summary, fetched_at, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            [title, normalized_title, author, language, genre, published_year, summary, fetched_at, created_at]
          )
          find(@db.last_insert_row_id)
        end

        def find(id)
          row = @db.execute("SELECT * FROM books WHERE id = ?", [id]).first
          row && Shared::Models::Book.from_row(row)
        end

        def find_by_normalized_title(normalized_title)
          row = @db.execute("SELECT * FROM books WHERE normalized_title = ?", [normalized_title]).first
          row && Shared::Models::Book.from_row(row)
        end

        def delete(id)
          @db.execute("DELETE FROM books WHERE id = ?", [id])
        end
      end
    end
  end
end
