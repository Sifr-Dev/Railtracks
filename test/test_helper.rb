ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module Railtracks
  # Small adapter helpers shared by the database-boundary tests. The receipt
  # guarantees are implemented for both SQLite and PostgreSQL, but the SQL used
  # to inspect and probe them is adapter-specific.
  module DatabaseHelpers
    def postgresql_adapter?
      ActiveRecord::Base.connection.adapter_name == "PostgreSQL"
    end

    def sqlite_adapter?
      !postgresql_adapter?
    end

    def json_array_literal(value)
      postgresql_adapter? ? "'#{value}'::jsonb" : "'#{value}'"
    end
  end
end

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include Railtracks::DatabaseHelpers
  end
end
