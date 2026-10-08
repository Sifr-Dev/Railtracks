# frozen_string_literal: true

require "test_helper"

module Railtracks
  # Verifies the extraction boundary: the demo app talks to gem-owned classes,
  # and the receipt model uses the prefixed engine table.
  class GemExtractionTest < ActiveSupport::TestCase
    test "the receipt model belongs to the gem and uses the engine table" do
      assert_operator ErasureReceipt, :<, Railtracks::ApplicationRecord
      assert_equal "railtracks_erasure_receipts", ErasureReceipt.table_name
    end

    test "the demo app does not define the extracted domain objects" do
      %w[Registry RetentionPeriod SchemaAudit SchemaFingerprint SubjectToken
         ErasureExecution ReceiptStore RecordedErasureExecution DueForErasure].each do |name|
        path = Rails.root.join("app/models/railtracks/#{name.underscore}.rb")

        refute path.exist?, "#{path} must live in the gem, not the demo app"
      end
    end

    test "the gem code does not hardcode the demo models" do
      gem_models = Rails.root.glob("railtracks/app/models/**/*.rb")

      assert_not_empty gem_models
      gem_models.each do |path|
        source = path.read
        refute_match(/\bUser\b/, source, "#{path} hardcodes User")
        refute_match(/\bNote\b/, source, "#{path} hardcodes Note")
      end
    end
  end
end
