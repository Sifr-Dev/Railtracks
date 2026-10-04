# frozen_string_literal: true

module Railtracks
  # Configuration is the whole public surface of the framework. A host app
  # enables only the tracks it wants and supplies the models and secrets each
  # track needs. Nothing is enabled by default.
  class Configuration
    TRACKS = %i[retention].freeze

    attr_accessor :receipt_secret, :registry, :model_classes

    def initialize
      @enabled_tracks = {}
      @model_classes = []
      @registry = nil
      @receipt_secret = nil
    end

    # Enables a track and optionally yields this configuration to the block.
    #
    #   Railtracks.configure do |config|
    #     config.track :retention do |retention|
    #       retention.receipt_secret = Rails.application.credentials.railtracks_secret
    #       retention.registry = Railtracks::Registry.from_yaml("config/railtracks.yml")
    #     end
    #   end
    def track(name)
      key = name.to_sym
      unless TRACKS.include?(key)
        raise ArgumentError, "Unknown Railtracks track: #{name.inspect}. " \
                             "Available tracks: #{TRACKS.join(", ")}"
      end

      @enabled_tracks[key] = true
      yield self if block_given?
      self
    end

    def track?(name)
      @enabled_tracks.key?(name.to_sym)
    end

    def enabled_tracks
      @enabled_tracks.keys.freeze
    end

    def validate!
      if track?(:retention)
        raise ArgumentError, "The retention track requires a registry" unless registry
        raise ArgumentError, "The retention track requires a receipt_secret" if receipt_secret.to_s.empty?
        raise ArgumentError, "The retention track requires at least one model class" if model_classes.empty?
      end
      self
    end
  end
end
