# Security model

Railtracks produces **technical evidence**. It is not a legal certificate and it
does not make a database operator trustworthy. This page states the assumptions
plainly so a reviewer can decide whether they hold.

## What a receipt proves

A receipt proves that this application, with this declaration set and schema
fingerprint, ran the recorded actions and stored a row whose SHA-256 fingerprint
and HMAC-SHA256 signature match the configured secret.

It does not prove that:

- the declaration was complete or lawful;
- every copy in every system was erased;
- a backup, replica, snapshot, WAL segment or free page no longer contains the
  value;
- a privileged operator did not drop triggers, edit rows and recompute the HMAC;
- the retention period satisfies a regulator or a contract.

## Integrity controls

Three independent layers protect a receipt:

1. **Active Record guard.** `ErasureReceipt#readonly?` returns true for a
   persisted row, so `save` and `destroy` through the model fail.
2. **Unique indexes.** `(subject_token, model, schema_fingerprint)` allows one
   receipt per plan; `idempotency_key` allows one receipt per request key. A
   retry returns the stored row or raises `ReceiptStore::PlanConflict`; it never
   overwrites evidence.
3. **Database triggers and constraints.** The engine migration rejects row
   `UPDATE` and `DELETE` on SQLite and PostgreSQL, and rejects `TRUNCATE` on a
   non-empty PostgreSQL table. Check constraints reject malformed tokens, model
   names, fingerprints, signatures and idempotency keys, including raw SQL that
   bypasses the model.

The append-only objects are ordinary database objects. A migration, a superuser
or a `DROP TRIGGER` can remove them. The tests prove they are present and reject
probed statements in the tested schema; they do not prevent an administrator
from changing the schema.

## Cryptographic choices

- **Subject token**: `railtracks:` plus HMAC-SHA256(secret, subject_ref) in
  lowercase hex. The original reference is never stored. A value already in the
  token format is passed through; any other string is hashed, so a caller cannot
  smuggle a chosen token-shaped value into the table.
- **Receipt fingerprint**: SHA-256 of the canonical JSON payload.
- **Receipt signature**: HMAC-SHA256 of the same canonical JSON payload.
- **Comparison**: `ActiveSupport::SecurityUtils.secure_compare` for both digests.
- **Timestamp**: UTC, truncated to microseconds before hashing and storing so
  the PostgreSQL round trip does not change the payload.

There is no key ID, key ring or historical verification path. Rotating the
secret makes receipts created with the old secret unverifiable. Keep old secrets
for as long as old receipts must verify.

If the secret and a subject token are both exposed, a low-entropy reference
(email address, customer number) can be guessed offline. Use a high-entropy
subject reference and protect the secret like any other production credential.

## Canonical payload

```json
{
  "domain": "railtracks.erasure-receipt.v1",
  "subject_token": "railtracks:<64 hex>",
  "model": "User",
  "schema_fingerprint": "<64 hex>",
  "actions": [
    { "column": "email", "action": "pseudonymized" }
  ],
  "completed_at": "2025-02-18T17:42:51.553401Z"
}
```

Actions are sorted by `[column, action]` and their values are strings, so the
payload does not depend on Ruby hash order or symbol/string input.

## Trust boundaries

- Callers are trusted application code. There is no HTTP endpoint that erases,
  reads or deletes receipts, no operator console and no multi-tenant
  authorization.
- The secret is supplied by the host through configuration. Railtracks does not
  provide a KMS, HSM, envelope encryption or secret storage.
- The database is assumed to enforce its own constraints and triggers. A
  compromised database administrator is outside the threat model.
- `SchemaAudit` covers only the model classes passed to it. A sibling service or
  warehouse is invisible to it.

## Operational guidance

- Store the receipt secret in credentials or a secret manager, not in source.
- Keep `schema_format = :sql` and review SQL dumps for trigger drift.
- Run the database-boundary tests against every adapter you deploy.
- Treat a report with `complete? == false` as inconclusive, not as "nothing
  due".
- Retain old secrets for the verification horizon of old receipts.
