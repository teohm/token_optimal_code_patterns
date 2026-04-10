# frozen_string_literal: true

module Metrics
  class ChangeAmplification
    def self.compute(before_ref:, after_ref: "HEAD", change_units: 1)
      new(before_ref:, after_ref:, change_units:).compute
    end

    def initialize(before_ref:, after_ref: "HEAD", change_units: 1)
      @before_ref = before_ref
      @after_ref = after_ref
      @change_units = change_units
    end

    def compute
      files = modified_files
      {
        files_modified: files,
        caf: files.length / @change_units
      }
    end

    private

    def modified_files
      output = `git diff --name-only #{@before_ref}..#{@after_ref} 2>/dev/null`
      output.strip.split("\n").reject(&:empty?)
    end
  end
end
