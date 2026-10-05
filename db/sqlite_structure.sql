CREATE TABLE "schema_migrations" ("version" varchar NOT NULL PRIMARY KEY);
CREATE TABLE "ar_internal_metadata" ("key" varchar NOT NULL PRIMARY KEY, "value" varchar, "created_at" datetime(6) NOT NULL, "updated_at" datetime(6) NOT NULL);
CREATE TABLE "users" ("id" integer PRIMARY KEY AUTOINCREMENT NOT NULL, "email" varchar, "name" varchar, "created_at" datetime(6) NOT NULL, "updated_at" datetime(6) NOT NULL, "subject_ref" varchar NOT NULL);
CREATE UNIQUE INDEX "index_users_on_subject_ref" ON "users" ("subject_ref");
CREATE TABLE "notes" ("id" integer PRIMARY KEY AUTOINCREMENT NOT NULL, "user_id" integer NOT NULL, "body" text, "token" varchar, "created_at" datetime(6) NOT NULL, "updated_at" datetime(6) NOT NULL, CONSTRAINT "fk_rails_7f2323ad43"
FOREIGN KEY ("user_id")
  REFERENCES "users" ("id")
);
CREATE INDEX "index_notes_on_user_id" ON "notes" ("user_id");
CREATE TABLE "railtracks_erasure_receipts" ("id" integer PRIMARY KEY AUTOINCREMENT NOT NULL, "subject_token" varchar NOT NULL, "model" varchar NOT NULL, "schema_fingerprint" varchar NOT NULL, "idempotency_key" varchar NOT NULL, "actions" json DEFAULT '[]' NOT NULL, "completed_at" datetime(6) NOT NULL, "fingerprint" varchar NOT NULL, "signature" varchar NOT NULL, "created_at" datetime(6) NOT NULL, "updated_at" datetime(6) NOT NULL, CONSTRAINT railtracks_erasure_receipts_subject_token_format CHECK (length(subject_token) = 75 AND subject_token GLOB 'railtracks:*' AND substr(subject_token, 12) NOT GLOB '*[^0-9a-f]*'), CONSTRAINT railtracks_erasure_receipts_model_format CHECK (model GLOB '[A-Z]*' AND model NOT GLOB '*[^A-Za-z0-9_:]*'), CONSTRAINT railtracks_erasure_receipts_schema_fingerprint_format CHECK (length(schema_fingerprint) = 64 AND schema_fingerprint NOT GLOB '*[^0-9a-f]*'), CONSTRAINT railtracks_erasure_receipts_idempotency_key_format CHECK (length(idempotency_key) BETWEEN 8 AND 128 AND idempotency_key GLOB '[A-Za-z0-9]*' AND idempotency_key NOT GLOB '*[^A-Za-z0-9._:-]*'), CONSTRAINT railtracks_erasure_receipts_fingerprint_format CHECK (length(fingerprint) = 64 AND fingerprint NOT GLOB '*[^0-9a-f]*'), CONSTRAINT railtracks_erasure_receipts_signature_format CHECK (length(signature) = 64 AND signature NOT GLOB '*[^0-9a-f]*'), CONSTRAINT railtracks_erasure_receipts_actions_array CHECK (json_valid(actions) AND json_type(actions) = 'array'));
CREATE UNIQUE INDEX "index_railtracks_erasure_receipts_on_plan_key" ON "railtracks_erasure_receipts" ("subject_token", "model", "schema_fingerprint");
CREATE UNIQUE INDEX "index_railtracks_erasure_receipts_on_idempotency_key" ON "railtracks_erasure_receipts" ("idempotency_key");
CREATE TRIGGER railtracks_erasure_receipts_row_append_only
  BEFORE UPDATE ON railtracks_erasure_receipts
  FOR EACH ROW
BEGIN
  SELECT RAISE(ABORT, 'railtracks_erasure_receipts is append-only (UPDATE rejected)');
END;
CREATE TRIGGER railtracks_erasure_receipts_delete_guard
  BEFORE DELETE ON railtracks_erasure_receipts
  FOR EACH ROW
BEGIN
  SELECT RAISE(ABORT, 'railtracks_erasure_receipts is append-only (DELETE rejected)');
END;
INSERT INTO "schema_migrations" (version) VALUES
('20261204000000'),
('20261126001726'),
('20261125124840'),
('20261125124839');

