# frozen_string_literal: true

require_relative "lib/railtracks/version"

Gem::Specification.new do |spec|
  spec.name        = "railtracks"
  spec.version     = Railtracks::VERSION
  spec.authors     = [ "Mohamed Abdullah Salahi" ]
  spec.email       = [ "Salahy@tutanota.com" ]

  spec.summary     = "Opt-in Rails tracks for data lifecycle and operational guarantees."
  spec.description = "Railtracks adds opt-in tracks to Rails applications. Each track " \
                     "provides a guarantee Rails leaves to the application, using " \
                     "ActiveRecord, Railties, generators and instrumentation rather than " \
                     "replacing Rails conventions."
  spec.homepage    = "https://github.com/Sifr-Dev/Railtracks"
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir[
    "lib/**/*",
    "app/**/*",
    "db/**/*",
    "docs/**/*",
    "README.md",
    "CHANGELOG.md",
    "LICENSE"
  ]
  spec.require_paths = [ "lib" ]

  spec.metadata = {
    "source_code_uri" => "https://github.com/Sifr-Dev/Railtracks",
    "changelog_uri" => "https://github.com/Sifr-Dev/Railtracks/blob/main/railtracks/CHANGELOG.md",
    "documentation_uri" => "https://github.com/Sifr-Dev/Railtracks/tree/main/railtracks/docs",
    "rubygems_mfa_required" => "true"
  }

  spec.add_dependency "activerecord", ">= 7.2"
  spec.add_dependency "railties", ">= 7.2"
end
