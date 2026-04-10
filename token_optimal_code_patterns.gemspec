# frozen_string_literal: true

require_relative "lib/token_optimal_code_patterns/version"

Gem::Specification.new do |spec|
  spec.name = "token_optimal_code_patterns"
  spec.version = TokenOptimalCodePatterns::VERSION
  spec.authors = ["Ming"]
  spec.summary = "Demonstrates token-optimal design patterns for AI-assisted development"
  spec.description = "A Ruby gem showcasing modularized interactor patterns and other " \
                     "design patterns that minimize token consumption while maintaining " \
                     "high cohesion and low coupling."
  spec.homepage = "https://github.com/ming/token_optimal_code_patterns"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE.txt"]
  spec.require_paths = ["lib"]

  spec.add_dependency "sqlite3", "~> 2.0"
end
