require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Railtracks
  class Application < Rails::Application
    # Initialize configuration defaults for the Rails version that is actually
    # installed. The CI matrix runs this dummy host on Rails 7.2, 8.0 and 8.1,
    # so hard-coding 8.1 would prevent the gem from being tested on the older
    # supported versions.
    config.load_defaults "#{Rails::VERSION::MAJOR}.#{Rails::VERSION::MINOR}"

    # The erasure-evidence boundary depends on check constraints and
    # append-only triggers, which schema.rb cannot represent. Keep the dumped
    # structure so a fresh database enforces the same guarantees as this one.
    config.active_record.schema_format = :sql

    # PostgreSQL and SQLite each keep their own structure dump, because the
    # trigger and constraint syntax differs. Development and test choose the
    # dump by adapter; production always runs PostgreSQL and always loads the
    # PostgreSQL dump. An explicit SCHEMA value still wins.
    unless Rails.env.production?
      if ENV.fetch("RAILTRACKS_DB_ADAPTER", "sqlite3") == "sqlite3"
        ENV["SCHEMA"] ||= "db/sqlite_structure.sql"
      end
    end

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
