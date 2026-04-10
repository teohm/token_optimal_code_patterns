# frozen_string_literal: true

module Metrics
  class ChurnComplexity
    LIB_GLOB = "lib/**/*.rb"

    QUADRANTS = {
      refactor: "high churn, high complexity",
      fine: "high churn, low complexity",
      tolerable: "low churn, high complexity",
      safe: "low churn, low complexity"
    }.freeze

    def self.compute(since: nil, path: ".")
      new(since:, path:).compute
    end

    def initialize(since: nil, path: ".")
      @since = since
      @path = path
    end

    def compute
      files = file_metrics
      return { summary: empty_summary, files: [] } if files.empty?

      median_churn = median(files.map { |f| f[:churn] })
      median_loc = median(files.map { |f| f[:loc] })

      classified = files.map do |f|
        f.merge(quadrant: classify(f[:churn], f[:loc], median_churn, median_loc))
      end

      summary = QUADRANTS.keys.each_with_object({}) do |q, h|
        h[q] = classified.count { |f| f[:quadrant] == q }
      end

      { summary:, files: classified }
    end

    private

    def file_metrics
      churn = churn_counts
      Dir.glob(File.join(@path, LIB_GLOB)).map do |file|
        relative = file.sub("#{@path}/", "")
        { file: relative, churn: churn[relative] || 0, loc: count_loc(file) }
      end
    end

    def churn_counts
      cmd = "git -C #{@path} log --format=format: --name-only"
      cmd += " --since='#{@since}'" if @since
      output = `#{cmd} 2>/dev/null`
      output.strip.split("\n")
        .reject(&:empty?)
        .tally
    end

    def count_loc(file)
      File.readlines(file, encoding: "utf-8")
        .reject { |line| line.strip.empty? || line.strip.start_with?("#") }
        .length
    end

    def median(values)
      sorted = values.sort
      mid = sorted.length / 2
      sorted.length.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2.0
    end

    def classify(churn, loc, median_churn, median_loc)
      high_churn = churn > median_churn
      high_loc = loc > median_loc
      if high_churn && high_loc then :refactor
      elsif high_churn then :fine
      elsif high_loc then :tolerable
      else :safe
      end
    end

    def empty_summary
      QUADRANTS.keys.each_with_object({}) { |q, h| h[q] = 0 }
    end
  end
end
