# frozen_string_literal: true

require "test_helper"

module Railtracks
  # These tests exercise the database boundary directly. Active Record model
  # guards are covered in ReceiptStoreTest; here every assertion goes through
  # raw SQL so a schema load that lost the constraints or triggers would fail.
  # The inspection queries and probe literals are adapter-specific; the
  # guarantees are not.
  class ErasureReceiptIntegrityTest < ActiveSupport::TestCase
    setup do
      @connection = ActiveRecord::Base.connection
      @table = @connection.quote_table_name("railtracks_erasure_receipts")
      @timestamp = "2025-01-06 12:00:00.000000"
      @receipt = ReceiptStore.new(secret: "test-secret").record(
        subject_token: SubjectToken.derive(secret: "test-secret", subject_ref: "subject-1"),
        model: "User",
        schema_fingerprint: "c" * 64,
        actions: [ { column: "email", action: "pseudonymized" } ],
        completed_at: Time.utc(2026, 1, 1, 12)
      )
    end

    # A rejected statement aborts the surrounding transaction. Put each
    # destructive probe in a savepoint so its rollback preserves the fixture
    # and leaves the test transaction usable for the assertions that follow.
    def expect_rejected_sql(exception = ActiveRecord::StatementInvalid)
      @connection.execute("SAVEPOINT railtracks_receipt_probe")
      yield
      raise "expected the database to reject this statement"
    rescue exception
      @connection.execute("ROLLBACK TO SAVEPOINT railtracks_receipt_probe")
    ensure
      @connection.execute("RELEASE SAVEPOINT railtracks_receipt_probe")
    end

    def trigger_names
      if postgresql_adapter?
        @connection.select_values(<<~SQL)
          SELECT tgname FROM pg_trigger
          WHERE tgrelid = 'railtracks_erasure_receipts'::regclass AND NOT tgisinternal
          ORDER BY tgname
        SQL
      else
        @connection.select_values(<<~SQL)
          SELECT name FROM sqlite_master
          WHERE type = 'trigger' AND tbl_name = 'railtracks_erasure_receipts'
          ORDER BY name
        SQL
      end
    end

    def unique_index_names
      if postgresql_adapter?
        @connection.select_values(<<~SQL)
          SELECT indexname FROM pg_indexes
          WHERE tablename = 'railtracks_erasure_receipts' AND indexdef LIKE '%UNIQUE%'
          ORDER BY indexname
        SQL
      else
        @connection.select_values(<<~SQL)
          SELECT name FROM sqlite_master
          WHERE type = 'index' AND tbl_name = 'railtracks_erasure_receipts' AND sql LIKE '%UNIQUE%'
          ORDER BY name
        SQL
      end
    end

    def insert_raw_receipt(subject_token:, model: "User", schema_fingerprint: "d" * 64,
      idempotency_key:, actions: "[]")
      @connection.execute(<<~SQL)
        INSERT INTO #{@table}
          (subject_token, model, schema_fingerprint, idempotency_key, actions, completed_at, fingerprint, signature, created_at, updated_at)
        VALUES
          ('#{subject_token}', '#{model}', '#{schema_fingerprint}', '#{idempotency_key}',
           #{json_array_literal(actions)}, '#{@timestamp}', '#{"e" * 64}', '#{"f" * 64}',
           '#{@timestamp}', '#{@timestamp}')
      SQL
    end

    test "the schema and triggers exist in the database" do
      triggers = trigger_names
      indexes = unique_index_names

      assert_includes triggers, "railtracks_erasure_receipts_row_append_only"
      if postgresql_adapter?
        assert_includes triggers, "railtracks_erasure_receipts_truncate_guard"
      else
        assert_includes triggers, "railtracks_erasure_receipts_delete_guard"
      end
      assert_includes indexes, "index_railtracks_erasure_receipts_on_plan_key"
      assert_includes indexes, "index_railtracks_erasure_receipts_on_idempotency_key"
    end

    test "direct SQL update and delete are rejected" do
      expect_rejected_sql { @connection.execute("UPDATE #{@table} SET model = 'Note' WHERE id = #{@receipt.id}") }
      expect_rejected_sql { @connection.execute("DELETE FROM #{@table} WHERE id = #{@receipt.id}") }

      assert_equal "User", @receipt.reload.model
    end

    test "bulk removal of evidence is rejected" do
      if postgresql_adapter?
        expect_rejected_sql { @connection.execute("TRUNCATE #{@table}") }
      else
        # SQLite has no TRUNCATE statement; DELETE is the bulk path and the
        # delete trigger is what rejects it.
        expect_rejected_sql { @connection.execute("DELETE FROM #{@table}") }
      end

      assert_equal 1, ErasureReceipt.count
    end

    test "check constraints reject malformed evidence even by raw SQL" do
      expect_rejected_sql do
        insert_raw_receipt(subject_token: "person@example.test", idempotency_key: "raw-insert-0001")
      end

      assert_equal 1, ErasureReceipt.count
    end

    test "the plan key is enforced by the database, not only by Ruby" do
      expect_rejected_sql(ActiveRecord::RecordNotUnique) do
        insert_raw_receipt(
          subject_token: @receipt.subject_token,
          schema_fingerprint: @receipt.schema_fingerprint,
          idempotency_key: "raw-insert-0002"
        )
      end
    end

    test "there is no route that erases, reads, or deletes receipts" do
      paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }

      assert_empty paths.grep(/erasure|receipt|railtracks/)
    end
  end
end
