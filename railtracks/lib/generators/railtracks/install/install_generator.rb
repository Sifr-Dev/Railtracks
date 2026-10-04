# frozen_string_literal: true

require "rails/generators"

module Railtracks
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Creates the Railtracks initializer. Copy the engine migrations with " \
           "`bin/rails railtracks:install:migrations`."

      def create_initializer
        template "initializer.rb", "config/initializers/railtracks.rb"
      end
    end
  end
end
