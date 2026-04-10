# frozen_string_literal: true

require "prism"

module Metrics
  class CrossModuleDeps
    USE_CASES_DIR = File.expand_path("../../lib/token_optimal_code_patterns/use_cases", __dir__)
    SHARED_DIR = File.expand_path("../../lib/token_optimal_code_patterns/shared", __dir__)

    class DependencyCollector < Prism::Visitor
      attr_reader :dependencies

      def initialize
        @dependencies = []
      end

      def visit_constant_path_node(node)
        root = node
        root = root.parent while root.parent.is_a?(Prism::ConstantPathNode)

        if root.parent.is_a?(Prism::ConstantReadNode)
          top_name = root.parent.name
          if top_name == :TokenOptimalCodePatterns
            @dependencies << root.name
          else
            @dependencies << top_name
          end
        end

        super
      end
    end

    def self.compute(module_path:)
      new(module_path:).compute
    end

    def self.compute_all
      modules = detect_all_modules
      modules.each_with_object({}) do |(name, path), result|
        data = new(module_path: path).compute
        result[name] = data[:cmd]
      end
    end

    def initialize(module_path:)
      @module_path = module_path
    end

    def compute
      own_name = detect_own_module_name
      all_names = self.class.detect_all_modules.keys
      deps = collect_dependencies
      external = deps
        .select { |name| all_names.include?(name) }
        .reject { |name| name == own_name }

      { module: own_name, cmd: external.length, dependencies: external }
    end

    def self.detect_all_modules
      modules = {}
      modules[:Shared] = SHARED_DIR if Dir.exist?(SHARED_DIR)

      if Dir.exist?(USE_CASES_DIR)
        Dir.children(USE_CASES_DIR)
          .select { |d| File.directory?(File.join(USE_CASES_DIR, d)) }
          .each { |d| modules[to_module_name(d)] = File.join(USE_CASES_DIR, d) }
      end

      modules
    end

    private

    def detect_own_module_name
      basename = File.basename(@module_path)
      if @module_path.include?("shared") || basename == "shared"
        :Shared
      else
        self.class.to_module_name(basename)
      end
    end

    def collect_dependencies
      ruby_files = Dir.glob(File.join(@module_path, "**", "*.rb"))
      ruby_files.flat_map { |f| parse_dependencies(File.read(f, encoding: "utf-8")) }.uniq
    end

    def parse_dependencies(source)
      tree = Prism.parse(source)
      collector = DependencyCollector.new
      tree.value.accept(collector)
      collector.dependencies.uniq
    end

    def self.to_module_name(dir_name)
      dir_name.split("_").map(&:capitalize).join.to_sym
    end
  end
end
