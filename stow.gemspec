# frozen_string_literal: true

require_relative "lib/stow/version"

Gem::Specification.new do |spec|
  spec.name = "stow"
  spec.version = Stow::VERSION
  spec.authors = ["Stowzilla"]
  spec.email = ["dev@stowzilla.com"]

  spec.summary = "Stow - a storage utilities library"
  spec.description = "Domain library for B2B temporary housing inventory management, " \
                     "including multi-tenant support, state machines, and deployment lifecycle tracking."
  spec.homepage = "https://github.com/stowzilla/stow"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/stowzilla/stow/tree/main"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir["lib/**/*", "LICENSE.txt", "README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_development_dependency "minitest", "~> 5.0"
  spec.add_development_dependency "rake", "~> 13.0"
end
