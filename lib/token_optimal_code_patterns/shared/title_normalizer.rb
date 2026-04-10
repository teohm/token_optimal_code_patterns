# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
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
