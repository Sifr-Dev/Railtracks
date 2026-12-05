# frozen_string_literal: true

require "railtracks/version"
require "railtracks/registry"
require "railtracks/retention_period"
require "railtracks/schema_audit"
require "railtracks/schema_fingerprint"
require "railtracks/subject_token"
require "railtracks/configuration"
require "railtracks/retention"
require "railtracks/engine" if defined?(Rails::Engine)

module Railtracks
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    # Validates and stores the configuration. An invalid retention track fails
    # here, during boot, instead of at the first erasure request.
    def configure
      yield configuration
      configuration.validate!
      @retention = nil
      configuration
    end

    # The configured retention services, or an error when the track is off.
    def retention
      unless configuration.track?(:retention)
        raise Configuration::Error, "The retention track is not enabled"
      end

      @retention ||= Retention.new(configuration)
    end

    def reset!
      @configuration = Configuration.new
      @retention = nil
    end
    alias reset_configuration! reset!
  end
end
