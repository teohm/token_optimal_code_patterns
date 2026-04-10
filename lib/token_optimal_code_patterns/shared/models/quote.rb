# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      Quote = Data.define(
        :id, :book_id, :text, :context, :chapter, :page_number, :rank, :created_at
      ) do
        def self.from_row(row)
          new(**members.to_h { |m| [m, row[m.to_s]] })
        end
      end
    end
  end
end
