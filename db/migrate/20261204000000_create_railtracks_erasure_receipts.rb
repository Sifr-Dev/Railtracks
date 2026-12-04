# frozen_string_literal: true

# Erasure receipts are the durable evidence that a declared erasure plan ran.
# Two unique indexes protect that evidence:
#
# * the plan key (subject token, model name, schema fingerprint) ensures one
#   receipt per executed plan, so a repeated request cannot inflate the record;
# * the idempotency key ensures one receipt per request, even if the plan
#   changed between retries.
#
# Triggers reject UPDATE and DELETE for every row. PostgreSQL also rejects
# TRUNCATE while the table still holds evidence; SQLite has no TRUNCATE
# statement, so its delete trigger covers bulk removal. An empty PostgreSQL
# table may be reset, which keeps test setup simple without weakening the guard
# for real data.
#
# The engine ships this migration for the host to install with:
#
#   bin/rails railtracks:install:migrations
#   bin/rails db:migrate
#
# The host must keep a SQL structure dump (`schema_format = :sql`), because
# schema.rb cannot represent these triggers and constraints. A schema.rb build
# would silently lose the append-only boundary.
class CreateRailtracksErasureReceipts < ActiveRecord::Migration[7.2]
  TABLE = :railtracks_erasure_receipts

  def up
    create_table TABLE do |t|
      t.string :subject_token, null: false
      t.string :model, null: false
      t.string :schema_fingerprint, null: false
      t.string :idempotency_key, null: false
      if postgresql?
        t.jsonb :actions, null: false, default: []
      else
        t.json :actions, null: false, default: []
      end
      t.datetime :completed_at, null: false
      t.string :fingerprint, null: false
      t.string :signature, null: false

      t.timestamps

      add_receipt_constraints(t)
    end

    add_index TABLE, [ :subject_token, :model, :schema_fingerprint ], unique: true,
      name: "index_railtracks_erasure_receipts_on_plan_key"
    add_index TABLE, :idempotency_key, unique: true,
      name: "index_railtracks_erasure_receipts_on_idempotency_key"

    if postgresql?
      execute postgresql_triggers
    else
      execute sqlite_update_trigger
      execute sqlite_delete_trigger
    end
  end

  def down
    if postgresql?
      execute <<~SQL
        DROP TRIGGER IF EXISTS railtracks_erasure_receipts_truncate_guard ON railtracks_erasure_receipts;
        DROP TRIGGER IF EXISTS railtracks_erasure_receipts_row_append_only ON railtracks_erasure_receipts;
        DROP FUNCTION IF EXISTS railtracks_erasure_receipts_truncate_guard();
        DROP FUNCTION IF EXISTS railtracks_erasure_receipts_row_append_only();
      SQL
    else
      execute "DROP TRIGGER IF EXISTS railtracks_erasure_receipts_delete_guard"
      execute "DROP TRIGGER IF EXISTS railtracks_erasure_receipts_row_append_only"
    end
    drop_table TABLE
  end

  private

  def postgresql?
    connection.adapter_name == "PostgreSQL"
  end

  def add_receipt_constraints(table)
    if postgresql?
      table.check_constraint "subject_token ~ '^railtracks:[0-9a-f]{64}$'",
        name: "railtracks_erasure_receipts_subject_token_format"
      table.check_constraint "model ~ '^[A-Z][A-Za-z0-9_:]*$'",
        name: "railtracks_erasure_receipts_model_format"
      table.check_constraint "schema_fingerprint ~ '^[0-9a-f]{64}$'",
        name: "railtracks_erasure_receipts_schema_fingerprint_format"
      table.check_constraint "idempotency_key ~ '^[A-Za-z0-9][A-Za-z0-9._:-]{7,127}$'",
        name: "railtracks_erasure_receipts_idempotency_key_format"
      table.check_constraint "fingerprint ~ '^[0-9a-f]{64}$'",
        name: "railtracks_erasure_receipts_fingerprint_format"
      table.check_constraint "signature ~ '^[0-9a-f]{64}$'",
        name: "railtracks_erasure_receipts_signature_format"
      table.check_constraint "jsonb_typeof(actions) = 'array'",
        name: "railtracks_erasure_receipts_actions_array"
    else
      # SQLite has no regular expression operator. Length plus GLOB gives the
      # same shape checks without a regular expression engine: the character
      # class negation rejects any character outside the accepted set.
      table.check_constraint "length(subject_token) = 75 AND subject_token GLOB 'railtracks:*' " \
        "AND substr(subject_token, 12) NOT GLOB '*[^0-9a-f]*'",
        name: "railtracks_erasure_receipts_subject_token_format"
      table.check_constraint "model GLOB '[A-Z]*' AND model NOT GLOB '*[^A-Za-z0-9_:]*'",
        name: "railtracks_erasure_receipts_model_format"
      table.check_constraint "length(schema_fingerprint) = 64 AND schema_fingerprint NOT GLOB '*[^0-9a-f]*'",
        name: "railtracks_erasure_receipts_schema_fingerprint_format"
      table.check_constraint "length(idempotency_key) BETWEEN 8 AND 128 " \
        "AND idempotency_key GLOB '[A-Za-z0-9]*' AND idempotency_key NOT GLOB '*[^A-Za-z0-9._:-]*'",
        name: "railtracks_erasure_receipts_idempotency_key_format"
      table.check_constraint "length(fingerprint) = 64 AND fingerprint NOT GLOB '*[^0-9a-f]*'",
        name: "railtracks_erasure_receipts_fingerprint_format"
      table.check_constraint "length(signature) = 64 AND signature NOT GLOB '*[^0-9a-f]*'",
        name: "railtracks_erasure_receipts_signature_format"
      table.check_constraint "json_valid(actions) AND json_type(actions) = 'array'",
        name: "railtracks_erasure_receipts_actions_array"
    end
  end

  def postgresql_triggers
    <<~SQL
      CREATE FUNCTION railtracks_erasure_receipts_row_append_only()
      RETURNS trigger
      LANGUAGE plpgsql
      AS $$
      BEGIN
        RAISE EXCEPTION 'railtracks_erasure_receipts is append-only (% rejected)', TG_OP
          USING ERRCODE = 'restrict_violation';
      END;
      $$;

      CREATE TRIGGER railtracks_erasure_receipts_row_append_only
        BEFORE UPDATE OR DELETE ON railtracks_erasure_receipts
        FOR EACH ROW EXECUTE FUNCTION railtracks_erasure_receipts_row_append_only();

      CREATE FUNCTION railtracks_erasure_receipts_truncate_guard()
      RETURNS trigger
      LANGUAGE plpgsql
      AS $$
      BEGIN
        IF EXISTS (SELECT 1 FROM railtracks_erasure_receipts) THEN
          RAISE EXCEPTION 'railtracks_erasure_receipts holds evidence and cannot be truncated'
            USING ERRCODE = 'restrict_violation';
        END IF;
        RETURN NULL;
      END;
      $$;

      CREATE TRIGGER railtracks_erasure_receipts_truncate_guard
        BEFORE TRUNCATE ON railtracks_erasure_receipts
        FOR EACH STATEMENT EXECUTE FUNCTION railtracks_erasure_receipts_truncate_guard();
    SQL
  end

  def sqlite_update_trigger
    <<~SQL
      CREATE TRIGGER railtracks_erasure_receipts_row_append_only
        BEFORE UPDATE ON railtracks_erasure_receipts
        FOR EACH ROW
      BEGIN
        SELECT RAISE(ABORT, 'railtracks_erasure_receipts is append-only (UPDATE rejected)');
      END
    SQL
  end

  def sqlite_delete_trigger
    <<~SQL
      CREATE TRIGGER railtracks_erasure_receipts_delete_guard
        BEFORE DELETE ON railtracks_erasure_receipts
        FOR EACH ROW
      BEGIN
        SELECT RAISE(ABORT, 'railtracks_erasure_receipts is append-only (DELETE rejected)');
      END
    SQL
  end
end
