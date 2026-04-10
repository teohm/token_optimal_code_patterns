# frozen_string_literal: true

require "sqlite3"

module TokenOptimalCodePatterns
  module Shared
    module Database
      DEFAULT_PATH = File.join(Dir.home, ".quote_keeper", "quotes.db")

      SCHEMA = <<~SQL
        CREATE TABLE IF NOT EXISTS books (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          normalized_title TEXT NOT NULL UNIQUE,
          author TEXT,
          language TEXT,
          genre TEXT,
          published_year INTEGER,
          summary TEXT,
          fetched_at TEXT NOT NULL,
          created_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS quotes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          book_id INTEGER NOT NULL REFERENCES books(id),
          text TEXT NOT NULL,
          context TEXT NOT NULL,
          chapter TEXT,
          page_number INTEGER,
          rank INTEGER NOT NULL,
          created_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS labels (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          quote_id INTEGER NOT NULL REFERENCES quotes(id),
          name TEXT NOT NULL,
          UNIQUE(quote_id, name)
        );
      SQL

      class << self
        def connection(path: nil)
          @connection ||= begin
            db_path = path || DEFAULT_PATH
            FileUtils.mkdir_p(File.dirname(db_path)) unless db_path == ":memory:"
            db = SQLite3::Database.new(db_path)
            db.results_as_hash = true
            db.execute("PRAGMA foreign_keys = ON")
            setup_schema!(db)
            db
          end
        end

        def reset!
          @connection&.close
          @connection = nil
        end

        private

        def setup_schema!(db)
          SCHEMA.split(";").each do |statement|
            statement = statement.strip
            db.execute(statement) unless statement.empty?
          end
        end
      end
    end
  end
end
