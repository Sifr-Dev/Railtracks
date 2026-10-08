# frozen_string_literal: true

require "test_helper"

module Railtracks
  class ConfigurationTest < ActiveSupport::TestCase
    def registry
      Registry.new([])
    end

    def configured
      Configuration.new.tap do |config|
        config.track(:retention) do |retention|
          retention.registry = registry
          retention.receipt_secret = "test-secret"
          retention.model_classes = [ User ]
          retention.target_model = User
        end
      end
    end

    test "accepts a complete retention configuration" do
      config = configured

      assert_same config, config.validate!
      assert config.track?(:retention)
      assert_equal %i[retention], config.enabled_tracks
      assert_equal "User", config.target_model_name
    end

    test "fails closed when the registry is missing or not a registry" do
      config = configured
      config.registry = nil
      assert_raises(Configuration::Error) { config.validate! }

      config.registry = "config/railtracks.yml"
      assert_raises(Configuration::Error) { config.validate! }
    end

    test "fails closed when the secret is missing" do
      config = configured
      config.receipt_secret = " "
      assert_raises(Configuration::Error) { config.validate! }
    end

    test "fails closed when no model classes are configured" do
      config = configured
      config.model_classes = []
      assert_raises(Configuration::Error) { config.validate! }

      config.model_classes = [ "User" ]
      assert_raises(Configuration::Error) { config.validate! }
    end

    test "requires the target model to be one of the managed models" do
      config = configured
      config.target_model = Note
      assert_raises(Configuration::Error) { config.validate! }

      config.target_model = "Note"
      assert_raises(Configuration::Error) { config.validate! }
    end

    test "rejects unknown tracks" do
      assert_raises(ArgumentError) { Configuration.new.track(:tenancy) }
    end
  end
end
