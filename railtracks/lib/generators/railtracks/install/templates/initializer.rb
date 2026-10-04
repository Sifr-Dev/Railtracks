# frozen_string_literal: true

# Railtracks is opt-in. Only the tracks enabled here are active.
#
# The retention track is being extracted from the demonstration application.
# Until that extraction is complete this initializer is the intended shape, not
# a stable public API.
Railtracks.configure do |config|
  # config.track :retention do |retention|
  #   retention.receipt_secret = Rails.application.credentials.railtracks_secret
  #   retention.registry = Railtracks::Registry.from_yaml(
  #     Rails.root.join("config/railtracks.yml")
  #   )
  #   retention.model_classes = [User, Note]
  # end
end
