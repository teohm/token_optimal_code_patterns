# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    class BaseInteractor
      def self.call(**kwargs)
        new(**kwargs).call
      end

      def call
        raise NotImplementedError, "#{self.class} must implement #call"
      end

      protected

      def success(value:)
        Result::Success.new(value: value)
      end

      def failure(error:)
        unless error.is_a?(DomainError)
          raise ArgumentError, "expected a DomainError, got #{error.class}"
        end

        Result::Failure.new(error: error)
      end
    end
  end
end
