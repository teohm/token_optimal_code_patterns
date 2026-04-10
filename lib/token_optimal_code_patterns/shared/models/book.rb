# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Models
      Book = Data.define(
        :id, :title, :normalized_title, :author, :language,
        :genre, :published_year, :summary, :fetched_at, :created_at
      ) do
        def self.from_row(row)
          new(**members.to_h { |m| [m, row[m.to_s]] })
        end
      end
    end
  end
end
