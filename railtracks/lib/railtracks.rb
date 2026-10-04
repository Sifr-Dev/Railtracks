# frozen_string_literal: true

require "railtracks/version"
require "railtracks/registry"
require "railtracks/retention_period"
require "railtracks/schema_audit"
require "railtracks/schema_fingerprint"
require "railtracks/subject_token"
require "railtracks/configuration"
require "railtracks/engine" if defined?(Rails::Engine)

module Railtracks
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
      configuration.validate!
      configuration
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end
