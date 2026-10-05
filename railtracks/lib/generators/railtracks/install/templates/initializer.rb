# frozen_string_literal: true

# Railtracks is opt-in. Only the tracks enabled here are active.
#
# Wrap configuration in to_prepare when model_classes references application
# classes, so development reloads keep the list current.
Rails.application.config.to_prepare do
  Railtracks.configure do |config|
    # config.track :retention do |retention|
    #   retention.receipt_secret = Rails.application.credentials.railtracks_secret
    #   retention.registry = Railtracks::Registry.from_yaml(
    #     Rails.root.join("config/railtracks.yml")
    #   )
    #   retention.model_classes = [User, Note]
    #   retention.target_model = User
    # end
  end
end
