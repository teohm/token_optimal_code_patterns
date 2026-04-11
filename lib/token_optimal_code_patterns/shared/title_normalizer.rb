# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    # Lives in Shared (not in any one use case) because 4+ use cases depend on it:
    # FetchQuotes, ViewQuotes, RefreshQuotes, SearchQuotes. The normalized_title column
    # in the books table is the deduplication mechanism — all lookups go through this.
    module TitleNormalizer
      def self.normalize(title)
        title
          .unicode_normalize(:nfkc)
          .downcase
          .gsub(/[[:punct:]]/, "")
          .gsub(/\s+/, " ")
          .strip
      end
    end
  end
end
