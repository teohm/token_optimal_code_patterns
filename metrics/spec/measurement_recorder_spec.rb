# frozen_string_literal: true

require_relative "../lib/measurement_recorder"
require "tmpdir"
require "yaml"

RSpec.describe Metrics::MeasurementRecorder do
  let(:tmpdir) { Dir.mktmpdir }
  let(:log_path) { File.join(tmpdir, "metrics_log.yml") }
  after { FileUtils.remove_entry(tmpdir) }

  describe ".record" do
    it "creates a new log file with one entry" do
      entry = { branch: "feature/foo", caf: 3 }
      described_class.record(entry, log_path:)

      log = YAML.safe_load_file(log_path)
      expect(log.length).to eq(1)
      expect(log[0]["branch"]).to eq("feature/foo")
      expect(log[0]["caf"]).to eq(3)
    end

    it "appends to existing log" do
      described_class.record({ branch: "first" }, log_path:)
      described_class.record({ branch: "second" }, log_path:)

      log = YAML.safe_load_file(log_path)
      expect(log.length).to eq(2)
      expect(log[0]["branch"]).to eq("first")
      expect(log[1]["branch"]).to eq("second")
    end

    it "adds timestamp automatically" do
      entry = described_class.record({ branch: "foo" }, log_path:)
      expect(entry["timestamp"]).to match(/\d{4}-\d{2}-\d{2}T/)
    end

    it "stringifies symbol keys" do
      described_class.record({ branch: "foo", cmd: { shared: 0 } }, log_path:)

      log = YAML.safe_load_file(log_path)
      expect(log[0]["cmd"]).to eq({ "shared" => 0 })
    end
  end

  describe ".load_log" do
    it "returns empty array for nonexistent file" do
      expect(described_class.load_log(log_path: "/nonexistent/path.yml")).to eq([])
    end

    it "returns existing entries" do
      described_class.record({ branch: "foo" }, log_path:)
      log = described_class.load_log(log_path:)
      expect(log.length).to eq(1)
    end
  end
end
