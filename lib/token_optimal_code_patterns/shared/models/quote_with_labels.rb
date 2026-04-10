# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      QuoteWithLabels = Data.define(*Quote.members, :labels) do
        def self.from_row(row)
          labels = row["labels"] ? row["labels"].split(",") : []
          attrs = Quote.members.to_h { |m| [m, row[m.to_s]] }
          new(**attrs, labels: labels)
        end
      end
    end
  end
end
