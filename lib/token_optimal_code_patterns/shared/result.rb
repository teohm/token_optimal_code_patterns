# frozen_string_literal: true

module TokenOptimalCodePatterns
  module Shared
    module Result
      class Success
        attr_reader :value

        def initialize(value:)
          @value = value
          freeze
        end

        def success? = true
        def failure? = false
      end

      class Failure
        attr_reader :error

        def initialize(error:)
          @error = error
          freeze
        end

        def success? = false
        def failure? = true
      end
    end
  end
end
