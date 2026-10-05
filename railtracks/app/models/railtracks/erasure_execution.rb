# frozen_string_literal: true

require "openssl"
require "time"

module Railtracks
  # Applies a declared erasure plan to one subject in a single transaction.
  #
  # There is no default target model. The model is either supplied when the
  # service is built (normally from `Railtracks.retention.target_model`) or
  # passed explicitly to `#call`. A missing target fails closed before any
  # write.
  class ErasureExecution
    class Error < StandardError; end
    class SubjectNotFound < Error; end
    class SchemaMismatch < Error; end
    class ConfigurationError < Error; end

    attr_reader :model

    def initialize(registry:, model_classes:, secret:, model: nil)
      raise ConfigurationError, "An erasure receipt secret is required" if secret.to_s.strip.empty?
      @registry = registry
      @model_classes = model_classes
      @secret = secret
      @model = normalize_model(model)
    end

    # Fail closed before any write: the target model must be known and every
    # column of the audited models must have a declaration.
    def validate!(model: @model, audit_models: nil)
      model = normalize_model(model)
      raise ConfigurationError, "A target model is required" if model.nil?

      model_class = @model_classes.find { |klass| klass.name == model }
      raise SchemaMismatch, "#{model} model is not loaded" unless model_class
      audit = SchemaAudit.new(@registry, audit_models || [ model_class ])
      findings = audit.findings.select { |finding| finding.model == model }
      raise SchemaMismatch, findings.map(&:message).join("; ") if findings.any?

      model_class
    end

    # Applies the declared plan in one transaction and returns a frozen receipt.
    def call(subject_ref, model: @model, audit_models: nil)
      raise SubjectNotFound, "Subject reference is required" if subject_ref.blank?
      model = normalize_model(model)
      model_class = validate!(model: model, audit_models: audit_models)
      fingerprint = schema_fingerprint
      completed_at = Time.now.utc

      receipt = nil
      model_class.transaction do
        record = model_class.find_by!(subject_ref: subject_ref)
        receipt = {
          subject: subject_token(subject_ref),
          model: model,
          actions: apply_plan(record, subject_ref, model),
          completed_at: completed_at,
          schema_fingerprint: fingerprint
        }
      end
      receipt[:actions].each(&:freeze)
      receipt.freeze
    end

    def subject_token(subject_ref)
      SubjectToken.derive(secret: @secret, subject_ref: subject_ref)
    end

    def schema_fingerprint
      SchemaFingerprint.new(registry: @registry, model_classes: @model_classes).to_s
    end

    private

    def normalize_model(model)
      return nil if model.nil?

      model.respond_to?(:name) ? model.name : model.to_s
    end

    def apply_plan(record, subject_ref, model)
      @registry.actions_for(model).map do |declaration|
        case declaration.action
        when :delete
          # Write only the declared column. update! would move updated_at even
          # when the plan says to retain it, so the receipt would claim a retain
          # that did not happen.
          record.update_columns(declaration.column => nil)
          { column: declaration.column, action: :deleted }
        when :pseudonymize
          value = declaration.column == "subject_ref" ? subject_token(subject_ref) : pseudonym(record, declaration.column)
          record.update_columns(declaration.column => value)
          { column: declaration.column, action: :pseudonymized }
        when :retain
          { column: declaration.column, action: :retained }
        end
      end
    end

    def pseudonym(record, column)
      "erased-#{OpenSSL::HMAC.hexdigest("SHA256", @secret, "#{record.class.name.underscore}:#{record.id}:#{column}")}"
    end
  end
end
