# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      BookListing = Data.define(*Book.members, :quote_count) do
        def self.from_row(row)
          new(**members.to_h { |m| [m, row[m.to_s]] })
        end
      end
    end
  end
end
