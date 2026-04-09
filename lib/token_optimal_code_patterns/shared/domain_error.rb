# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    class DomainError
      attr_reader :message, :details

      def initialize(message, details: nil)
        @message = message
        @details = details
        freeze
      end
    end
  end
end
