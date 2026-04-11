# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      QuoteWithLabels = Data.define(*Quote.members, :labels) do
        def self.from_row(row)
          # labels is Array<String>, not Array<Label>. GROUP_CONCAT aggregates label names
          # into a comma-separated string in the query layer; we split it here. This is a
          # deliberate CQRS read-model optimisation — one SQL row, no N+1 lookups.
          # Assert with `q.labels.include?("resilience")`, not `q.labels.map(&:name)`.
          labels = row["labels"] ? row["labels"].split(",") : []
          attrs = Quote.members.to_h { |m| [m, row[m.to_s]] }
          new(**attrs, labels: labels)
        end
      end
    end
  end
end
