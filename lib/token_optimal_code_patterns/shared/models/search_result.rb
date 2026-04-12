# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      SearchResult = Data.define(*QuoteWithLabels.members, :book_title) do
        def self.from_row(row)
          labels = row["labels"] ? row["labels"].split(",") : []
          attrs = Quote.members.to_h { |m| [m, row[m.to_s]] }
          new(**attrs, labels: labels, book_title: row["book_title"])
        end
      end
    end
  end
end
