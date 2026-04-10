# frozen_string_literal: true

require "yaml"
require "time"

module Metrics
  class MeasurementRecorder
    LOG_PATH = File.expand_path("../metrics_log.yml", __dir__)

    def self.record(entry, log_path: LOG_PATH)
      new(log_path:).record(entry)
    end

    def self.load_log(log_path: LOG_PATH)
      new(log_path:).load_log
    end

    def initialize(log_path: LOG_PATH)
      @log_path = log_path
    end

    def record(entry)
      entry = { "timestamp" => Time.now.utc.iso8601 }.merge(stringify_keys(entry))
      existing = load_log
      existing << entry
      File.write(@log_path, YAML.dump(existing))
      entry
    end

    def load_log
      return [] unless File.exist?(@log_path)

      YAML.safe_load_file(@log_path, permitted_classes: [Symbol]) || []
    end

    private

    def stringify_keys(obj)
      case obj
      when Hash
        obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify_keys(v) }
      when Array
        obj.map { |v| stringify_keys(v) }
      else
        obj
      end
    end
  end
end
