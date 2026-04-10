# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "token_optimal_code_patterns/shared/database"

RSpec.describe TokenOptimalCodePatterns::Shared::Database do
  after(:each) { described_class.reset! }

  describe ".connection" do
    it "returns a SQLite3::Database" do
      db = described_class.connection(path: ":memory:")
      expect(db).to be_a(SQLite3::Database)
    end

    it "creates the books table" do
      db = described_class.connection(path: ":memory:")
      tables = db.execute("SELECT name FROM sqlite_master WHERE type='table'").map { |r| r["name"] }
      expect(tables).to include("books")
    end

    it "creates the quotes table" do
      db = described_class.connection(path: ":memory:")
      tables = db.execute("SELECT name FROM sqlite_master WHERE type='table'").map { |r| r["name"] }
      expect(tables).to include("quotes")
    end

    it "creates the labels table" do
      db = described_class.connection(path: ":memory:")
      tables = db.execute("SELECT name FROM sqlite_master WHERE type='table'").map { |r| r["name"] }
      expect(tables).to include("labels")
    end

    it "returns the same connection on subsequent calls" do
      db1 = described_class.connection(path: ":memory:")
      db2 = described_class.connection(path: ":memory:")
      expect(db1).to equal(db2)
    end

    it "has foreign keys enabled" do
      db = described_class.connection(path: ":memory:")
      result = db.execute("PRAGMA foreign_keys").first
      expect(result["foreign_keys"]).to eq(1)
    end
  end

  describe ".reset!" do
    it "clears the connection so a new one is created on next call" do
      db1 = described_class.connection(path: ":memory:")
      described_class.reset!
      db2 = described_class.connection(path: ":memory:")
      expect(db1).not_to equal(db2)
    end
  end
end
