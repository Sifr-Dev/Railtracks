# frozen_string_literal: true

require_relative "boot"

# Only the railties the dummy host needs. It is not a web application: it
# exists to prove the framework's claims against a real Active Record model.
require "active_record/railtie"
require "rails/test_unit/railtie"

module Railtracks
  class Application < Rails::Application
    config.load_defaults "#{Rails::VERSION::MAJOR}.#{Rails::VERSION::MINOR}"

    # The erasure-evidence boundary depends on check constraints and
    # append-only triggers, which schema.rb cannot represent. Load the dumped
    # structure so a fresh database enforces the same guarantees as the real
    # migration.
    config.active_record.schema_format = :sql

    if ENV.fetch("RAILTRACKS_DB_ADAPTER", "sqlite3") == "sqlite3"
      ENV["SCHEMA"] ||= "db/sqlite_structure.sql"
    else
      ENV["SCHEMA"] ||= "db/structure.sql"
    end
  end
end

require "railtracks"
