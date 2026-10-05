# frozen_string_literal: true

# The demonstration application is the test host for the railtracks gem. The
# gem ships no enabled track by default; this initializer is the equivalent of
# running `bin/rails generate railtracks:install` in a real host.
#
# to_prepare keeps the configured model classes fresh when development code is
# reloaded while still validating the retention track during boot.
Rails.application.config.to_prepare do
  Railtracks.configure do |config|
    config.track :retention do |retention|
      retention.receipt_secret = ENV.fetch(
        "RAILTRACKS_RECEIPT_SECRET",
        ENV.fetch("RAILTRACKS_SECRET", "railtracks-demo-receipt-secret")
      )
      retention.registry = Railtracks::Registry.from_yaml(Rails.root.join("config/erasure.demo.yml"))
      retention.model_classes = [ User, Note ]
      retention.target_model = User
    end
  end
end
