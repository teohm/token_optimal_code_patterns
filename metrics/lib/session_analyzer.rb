# frozen_string_literal: true

require "json"

module Metrics
  class SessionAnalyzer
    PROJECT_DIR = File.expand_path(
      "~/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns"
    )

    def self.analyze(branch:, project_dir: PROJECT_DIR)
      new(branch:, project_dir:).analyze
    end

    def initialize(branch:, project_dir: PROJECT_DIR)
      @branch = branch
      @project_dir = project_dir
    end

    def analyze
      messages = matching_messages
      input = sum_field(messages, "input_tokens")
      cache_creation = sum_field(messages, "cache_creation_input_tokens")
      {
        sessions: session_ids(messages),
        input_tokens: input,
        output_tokens: sum_field(messages, "output_tokens"),
        cache_read_input_tokens: sum_field(messages, "cache_read_input_tokens"),
        cache_creation_input_tokens: cache_creation,
        effective_input_tokens: input + cache_creation,
        files_read: extract_files_read(messages)
      }
    end

    private

    def matching_messages
      jsonl_files.flat_map { |path| messages_for_branch(path) }
    end

    def jsonl_files
      Dir.glob(File.join(@project_dir, "*.jsonl"))
    end

    def messages_for_branch(path)
      messages = []
      File.foreach(path, encoding: "utf-8") do |line|
        record = JSON.parse(line)
        next unless record["type"] == "assistant"
        next unless record["gitBranch"] == @branch

        messages << record
      end
      messages
    end

    def session_ids(messages)
      messages.map { |m| m["sessionId"] }.uniq
    end

    def sum_field(messages, field)
      messages.sum { |m| m.dig("message", "usage", field) || 0 }
    end

    def extract_files_read(messages)
      messages
        .flat_map { |m| tool_uses(m, "Read") }
        .map { |tool| tool.dig("input", "file_path") }
        .compact
        .uniq
    end

    def tool_uses(message, tool_name)
      (message.dig("message", "content") || [])
        .select { |c| c["type"] == "tool_use" && c["name"] == tool_name }
    end
  end
end
