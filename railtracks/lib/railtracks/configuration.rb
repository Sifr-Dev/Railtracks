# frozen_string_literal: true

module Railtracks
  # Configuration is the whole public surface of the framework. A host app
  # enables only the tracks it wants and supplies the models and secrets each
  # track needs. Nothing is enabled by default.
  class Configuration
    class Error < StandardError; end

    TRACKS = %i[retention].freeze

    attr_accessor :receipt_secret, :registry, :model_classes, :target_model

    def initialize
      @enabled_tracks = {}
      @model_classes = []
      @registry = nil
      @receipt_secret = nil
      @target_model = nil
    end

    # Enables a track and optionally yields this configuration to the block.
    #
    #   Railtracks.configure do |config|
    #     config.track :retention do |retention|
    #       retention.receipt_secret = Rails.application.credentials.railtracks_secret
    #       retention.registry = Railtracks::Registry.from_yaml("config/railtracks.yml")
    #       retention.model_classes = [User, Note]
    #       retention.target_model = User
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

    # The configured target model as a canonical class name, or nil when the
    # host has not chosen one. Services that erase data require a target.
    def target_model_name
      case target_model
      when nil
        nil
      when String
        target_model
      when Class
        target_model.name
      else
        raise Error, "target_model must be a model class or a class name, got #{target_model.inspect}"
      end
    end

    def validate!
      return self unless track?(:retention)

      unless registry.is_a?(Registry)
        raise Error, "The retention track requires a Railtracks::Registry"
      end
      if receipt_secret.to_s.strip.empty?
        raise Error, "The retention track requires a receipt_secret"
      end
      unless model_classes.is_a?(Array) && model_classes.any?
        raise Error, "The retention track requires at least one model class"
      end
      unless model_classes.all? { |klass| model_class?(klass) }
        raise Error, "model_classes must contain Active Record model classes"
      end
      if target_model
        name = target_model_name
        unless model_classes.any? { |klass| klass.name == name }
          raise Error, "target_model #{name.inspect} must be included in model_classes"
        end
      end

      self
    end

    private

    def model_class?(value)
      value.is_a?(Class) &&
        value.name &&
        value.respond_to?(:column_names) &&
        value.respond_to?(:find_by)
    end
  end
end
