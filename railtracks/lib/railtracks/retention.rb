# frozen_string_literal: true

module Railtracks
  # The configured services of the retention track.
  #
  # `Railtracks.retention` returns this object after the host has configured
  # the retention track. It is a thin factory over the domain services so
  # application code does not have to repeat the registry, secret, model list
  # and target model at every call site.
  #
  #   receipt = Railtracks.retention.recorded_execution.call(subject_ref)
  #   report  = Railtracks.retention.due_for_erasure.call
  class Retention
    attr_reader :configuration

    def initialize(configuration = Railtracks.configuration)
      @configuration = configuration
      unless configuration.track?(:retention)
        raise Configuration::Error, "The retention track is not enabled"
      end
    end

    def registry
      configuration.registry
    end

    def receipt_secret
      configuration.receipt_secret
    end

    def model_classes
      configuration.model_classes
    end

    def target_model
      configuration.target_model_name
    end

    def store
      ReceiptStore.new(secret: receipt_secret)
    end

    def execution(model: target_model)
      require_target!(model)
      ErasureExecution.new(
        registry: registry,
        model_classes: model_classes,
        secret: receipt_secret,
        model: model
      )
    end

    def recorded_execution(model: target_model)
      require_target!(model)
      RecordedErasureExecution.new(
        execution: execution(model: model),
        store: store,
        model: model
      )
    end

    def due_for_erasure(now: Time.now.utc)
      DueForErasure.new(registry: registry, secret: receipt_secret, now: now)
    end

    private

    def require_target!(model)
      return unless model.nil?

      raise Configuration::Error, "The retention track requires a target_model or an explicit model:"
    end
  end
end
