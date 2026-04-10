# frozen_string_literal: true

require_relative "../lib/session_analyzer"
require "tmpdir"
require "json"

RSpec.describe Metrics::SessionAnalyzer do
  let(:tmpdir) { Dir.mktmpdir }
  after { FileUtils.remove_entry(tmpdir) }

  def write_jsonl(filename, records)
    File.write(File.join(tmpdir, filename), records.map { |r| JSON.generate(r) }.join("\n") + "\n")
  end

  def assistant_message(session_id:, branch:, input_tokens:, output_tokens:, cache_read: 0, cache_creation: 0, tool_uses: [])
    {
      "type" => "assistant",
      "sessionId" => session_id,
      "gitBranch" => branch,
      "message" => {
        "usage" => {
          "input_tokens" => input_tokens,
          "output_tokens" => output_tokens,
          "cache_read_input_tokens" => cache_read,
          "cache_creation_input_tokens" => cache_creation
        },
        "content" => tool_uses
      }
    }
  end

  def read_tool_use(file_path)
    { "type" => "tool_use", "name" => "Read", "input" => { "file_path" => file_path } }
  end

  def grep_tool_use(pattern)
    { "type" => "tool_use", "name" => "Grep", "input" => { "pattern" => pattern } }
  end

  def user_message(session_id:, branch:)
    { "type" => "user", "sessionId" => session_id, "gitBranch" => branch, "message" => { "content" => "hello" } }
  end

  describe ".analyze" do
    it "sums tokens from matching branch messages only" do
      write_jsonl("session-1.jsonl", [
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 100, output_tokens: 20),
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 200, output_tokens: 30),
        assistant_message(session_id: "s1", branch: "main", input_tokens: 999, output_tokens: 999)
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:input_tokens]).to eq(300)
      expect(result[:output_tokens]).to eq(50)
    end

    it "aggregates across multiple session files" do
      write_jsonl("session-1.jsonl", [
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 100, output_tokens: 10)
      ])
      write_jsonl("session-2.jsonl", [
        assistant_message(session_id: "s2", branch: "feature/foo", input_tokens: 200, output_tokens: 20)
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:input_tokens]).to eq(300)
      expect(result[:output_tokens]).to eq(30)
      expect(result[:sessions]).to contain_exactly("s1", "s2")
    end

    it "returns empty results when no messages match" do
      write_jsonl("session-1.jsonl", [
        assistant_message(session_id: "s1", branch: "main", input_tokens: 100, output_tokens: 10)
      ])

      result = described_class.analyze(branch: "feature/nonexistent", project_dir: tmpdir)

      expect(result[:input_tokens]).to eq(0)
      expect(result[:output_tokens]).to eq(0)
      expect(result[:sessions]).to be_empty
      expect(result[:files_read]).to be_empty
    end

    it "extracts unique files read from Read tool uses" do
      write_jsonl("session-1.jsonl", [
        assistant_message(
          session_id: "s1", branch: "feature/foo", input_tokens: 10, output_tokens: 5,
          tool_uses: [read_tool_use("/path/a.rb"), read_tool_use("/path/b.rb")]
        ),
        assistant_message(
          session_id: "s1", branch: "feature/foo", input_tokens: 10, output_tokens: 5,
          tool_uses: [read_tool_use("/path/a.rb"), read_tool_use("/path/c.rb")]
        )
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:files_read]).to contain_exactly("/path/a.rb", "/path/b.rb", "/path/c.rb")
    end

    it "ignores non-Read tool uses" do
      write_jsonl("session-1.jsonl", [
        assistant_message(
          session_id: "s1", branch: "feature/foo", input_tokens: 10, output_tokens: 5,
          tool_uses: [grep_tool_use("pattern"), read_tool_use("/path/a.rb")]
        )
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:files_read]).to eq(["/path/a.rb"])
    end

    it "sums cache tokens and computes effective_input_tokens" do
      write_jsonl("session-1.jsonl", [
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 10, output_tokens: 5, cache_read: 100, cache_creation: 50),
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 10, output_tokens: 5, cache_read: 200, cache_creation: 30)
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:cache_read_input_tokens]).to eq(300)
      expect(result[:cache_creation_input_tokens]).to eq(80)
      expect(result[:effective_input_tokens]).to eq(100) # 20 input + 80 cache_creation
    end

    it "ignores non-assistant message types" do
      write_jsonl("session-1.jsonl", [
        user_message(session_id: "s1", branch: "feature/foo"),
        assistant_message(session_id: "s1", branch: "feature/foo", input_tokens: 100, output_tokens: 10)
      ])

      result = described_class.analyze(branch: "feature/foo", project_dir: tmpdir)

      expect(result[:input_tokens]).to eq(100)
    end

    context "with real session data" do
      it "parses an actual project session file" do
        real_dir = File.expand_path("~/.claude/projects/-Users-ming-agents-zone-projects-token-optimal-code-patterns")
        skip "No real session data available" unless Dir.glob(File.join(real_dir, "*.jsonl")).any?

        result = described_class.analyze(branch: "main", project_dir: real_dir)

        expect(result[:input_tokens]).to be > 0
        expect(result[:sessions]).not_to be_empty
      end
    end
  end
end
