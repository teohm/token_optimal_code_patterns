# frozen_string_literal: true

require_relative "../lib/cross_module_deps"
require "tmpdir"

RSpec.describe Metrics::CrossModuleDeps do
  describe Metrics::CrossModuleDeps::DependencyCollector do
    def collect(source)
      tree = Prism.parse(source)
      collector = described_class.new
      tree.value.accept(collector)
      collector.dependencies.uniq
    end

    it "detects simple constant path references" do
      expect(collect("Shared::Result::Success")).to include(:Shared)
    end

    it "detects deeply nested references" do
      expect(collect("FetchQuotes::Internals::IsbnValidator")).to include(:FetchQuotes)
    end

    it "skips TokenOptimalCodePatterns root and uses second level" do
      expect(collect("TokenOptimalCodePatterns::Shared::Result")).to include(:Shared)
      expect(collect("TokenOptimalCodePatterns::Shared::Result")).not_to include(:TokenOptimalCodePatterns)
    end

    it "handles multiple references" do
      source = <<~RUBY
        Shared::Result::Success
        FetchQuotes::Interactor.call
        Shared::DomainError
      RUBY
      deps = collect(source)
      expect(deps).to contain_exactly(:Shared, :FetchQuotes)
    end

    it "returns empty for no constant paths" do
      expect(collect("x = 1 + 2")).to be_empty
    end

    it "handles standalone constants (no path)" do
      expect(collect("String")).to be_empty
    end
  end

  describe ".compute" do
    let(:tmpdir) { Dir.mktmpdir }
    after { FileUtils.remove_entry(tmpdir) }

    def write_module_file(module_dir, filename, content)
      path = File.join(tmpdir, module_dir)
      FileUtils.mkdir_p(path)
      File.write(File.join(path, filename), content)
    end

    it "returns CMD 0 for a module with no external references" do
      write_module_file("shared", "result.rb", <<~RUBY)
        module TokenOptimalCodePatterns
          module Shared
            module Result
              class Success; end
            end
          end
        end
      RUBY

      result = described_class.compute(module_path: File.join(tmpdir, "shared"))
      expect(result[:cmd]).to eq(0)
      expect(result[:dependencies]).to be_empty
    end

    it "detects cross-module dependencies and filters self-references" do
      write_module_file("fetch_quotes", "interactor.rb", <<~RUBY)
        module TokenOptimalCodePatterns
          module FetchQuotes
            class Interactor
              def call
                Shared::Result::Success.new(value: "ok")
                FetchQuotes::Internals::Validator.new
              end
            end
          end
        end
      RUBY

      # Stub detect_all_modules to include our test modules
      allow(described_class).to receive(:detect_all_modules).and_return({
        Shared: File.join(tmpdir, "shared"),
        FetchQuotes: File.join(tmpdir, "fetch_quotes")
      })

      result = described_class.compute(module_path: File.join(tmpdir, "fetch_quotes"))
      expect(result[:module]).to eq(:FetchQuotes)
      expect(result[:cmd]).to eq(1)
      expect(result[:dependencies]).to eq([:Shared])
    end

    it "filters out stdlib references" do
      write_module_file("fetch_quotes", "interactor.rb", <<~RUBY)
        File.read("foo")
        JSON.parse("{}")
        Shared::Result::Success.new(value: "ok")
      RUBY

      allow(described_class).to receive(:detect_all_modules).and_return({
        Shared: File.join(tmpdir, "shared"),
        FetchQuotes: File.join(tmpdir, "fetch_quotes")
      })

      result = described_class.compute(module_path: File.join(tmpdir, "fetch_quotes"))
      expect(result[:cmd]).to eq(1)
      expect(result[:dependencies]).to eq([:Shared])
    end
  end

  describe ".compute_all" do
    it "returns CMD for all modules in the project" do
      result = described_class.compute_all
      expect(result).to be_a(Hash)
      expect(result).to have_key(:Shared)
      expect(result[:Shared]).to eq(0)
    end
  end

  context "against real shared/ code" do
    it "returns CMD 0 for shared module" do
      shared_path = File.expand_path("../../lib/token_optimal_code_patterns/shared", __dir__)
      skip "shared/ not found" unless Dir.exist?(shared_path)

      result = described_class.compute(module_path: shared_path)
      expect(result[:cmd]).to eq(0)
    end
  end
end
