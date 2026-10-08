# frozen_string_literal: true

require "test_helper"

module Railtracks
  class RetentionAccessorTest < ActiveSupport::TestCase
    test "Railtracks.retention exposes the configured services" do
      retention = Railtracks.retention

      assert_kind_of Registry, retention.registry
      assert_equal "railtracks-demo-receipt-secret", retention.receipt_secret
      assert_equal [ User, Note ], retention.model_classes
      assert_equal "User", retention.target_model
    end

    test "builds the configured services without a hardcoded model" do
      retention = Railtracks.retention

      assert_kind_of ReceiptStore, retention.store
      assert_kind_of DueForErasure, retention.due_for_erasure
      assert_equal "User", retention.execution.model
      assert_equal "User", retention.recorded_execution.model
    end

    test "an explicit model overrides the configured target" do
      assert_equal "Note", Railtracks.retention.execution(model: "Note").model
    end

    test "retention is unavailable when the track is disabled" do
      assert_raises(Configuration::Error) { Retention.new(Configuration.new) }
    end
  end
end
