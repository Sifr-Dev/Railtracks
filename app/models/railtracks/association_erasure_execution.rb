# frozen_string_literal: true

module Railtracks
  # Demonstration-only workflow: erase a User together with its Notes.
  #
  # This class deliberately stays in the demonstration application because it
  # knows the concrete `User has_many :notes` shape. The gem ships the generic
  # executor; a host that needs association erasure can write the same kind of
  # adapter around its own associations.
  class AssociationErasureExecution
    def initialize(registry:, model_classes:, secret:)
      @base = ErasureExecution.new(registry: registry, model_classes: model_classes, secret: secret, model: "User")
      @registry = registry
      @model_classes = model_classes
      @secret = secret
    end

    def call(subject_ref)
      model_class = @model_classes.find { |klass| klass.name == "User" }
      raise ErasureExecution::SchemaMismatch, "User model is not loaded" unless model_class
      audit = SchemaAudit.new(@registry, @model_classes)
      findings = audit.findings
      raise ErasureExecution::SchemaMismatch, findings.map(&:message).join("; ") if findings.any?

      model_class.transaction do
        user = model_class.find_by!(subject_ref: subject_ref)
        note_class = @model_classes.find { |klass| klass.name == "Note" }
        if note_class
          user.notes.find_each do |note|
            apply_note_actions(note)
          end
        end
        @base.call(subject_ref, model: model_class, audit_models: [ model_class ])
      end
    end

    private

    def apply_note_actions(note)
      @registry.actions_for("Note").each do |declaration|
        case declaration.action
        when :delete
          note.update_columns(declaration.column => nil)
        when :pseudonymize
          note.update_columns(declaration.column => "erased-#{OpenSSL::HMAC.hexdigest("SHA256", @secret, "note:#{note.id}:#{declaration.column}")}")
        end
      end
    end
  end
end
