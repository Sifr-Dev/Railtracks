# Limits

**English** | [العربية](ar/limits.md)

Railtracks is a technical control, not legal advice. It produces evidence about
what a specific Rails application executed against a specific database. It does
not decide whether a retention period, a declaration or an erasure is lawful,
and it does not certify compliance with any regulation.

## Scope of a declaration

- Coverage is checked only against the model classes passed to `SchemaAudit`,
  `ErasureExecution` or `AssociationErasureExecution`. A model that is never
  passed is invisible to the audit. Declaring every column of `User` does not
  prove that `Invoice`, `AuditLog`, a sibling service or a data warehouse was
  considered.
- The declaration set is human input. A field classified as `retain` without a
  good reason, or a personal field omitted from the model list, produces
  internally consistent evidence for the wrong plan.
- `category` is an annotation. It does not enforce a policy and it is not part
  of the schema fingerprint.
- Execution covers one target model at a time, plus the single declared
  `User has_many :notes` workflow. Arbitrary association graphs, polymorphic
  relations, join tables and denormalised copies are not discovered.

## What erasure means here

- `delete` writes `NULL` to the declared column. It does not delete the row.
  Other columns, the primary key and any undeclared data remain.
- `pseudonymize` writes a deterministic value derived from the secret and the
  row. It removes the original value from the current row, but the result is
  still a stable identifier: the same input produces the same output, so it can
  be linked across runs by anyone who can compute it. It is pseudonymisation,
  not anonymisation.
- The subject token is an HMAC of the subject reference. If the secret and a
  token are both exposed, a low-entropy subject reference (an email address, a
  customer number) can be guessed offline. Use a high-entropy reference and
  protect the secret.
- SQLite may retain old bytes in free pages or a write-ahead log. PostgreSQL
  keeps old tuple versions until vacuum. Filesystem snapshots, backups, binary
  logs and replicas are outside this application. The SQL row no longer returns
  the value; that is not the same as physical media sanitisation.
- No ActiveStorage attachment, external API, search index, cache, queue payload
  or third-party processor is erased. Those need separate adapters and separate
  evidence.
- `DueForErasure` reports due receipts; it does not erase anything and does not
  schedule work.

## Integrity and trust

- The HMAC detects a changed row only if the verifier has the secret. Someone
  who controls the database can drop the triggers, edit rows and recompute the
  HMAC. The receipt is tamper-evident under the stated secret and database
  assumptions, not tamper-proof against a privileged operator.
- The append-only triggers are database objects. A migration, a superuser or a
  `DROP TRIGGER` can remove them. The tests prove they are present and reject
  the probed statements in the tested schema; they do not prevent an
  administrator from changing the schema.
- `readonly?` and the model validations are application guards. Raw SQL and
  direct database access are governed by the database constraints and triggers,
  not by Active Record.
- Secret rotation invalidates receipts created with the old secret. There is no
  key ID, key ring or historical verification path. Retain old secrets for as
  long as old receipts must be verifiable, or accept that they become
  unverifiable.
- The secret is supplied by the caller. Railtracks does not provide a KMS, HSM,
  envelope encryption or secret storage. A secret in an environment variable, a
  credentials file or a shell history has the usual exposure.
- Receipts store model and column names and action outcomes. They do not store
  field values or the original subject reference, but the column names can
  still reveal schema structure.

## Retention semantics

- Durations are fixed seconds: one month is 30 days, one year is 365 days. They
  are not calendar months or calendar years, and leap days are not modelled.
- A due date is computed from the current declaration set, not from a copy in
  the receipt. Changing a retention period changes future answers for existing
  receipts. Comparing the receipt's schema fingerprint with the current
  fingerprint is a manual step; `DueForErasure` does not decide whether the
  drift is acceptable.
- The clock is the application's clock. A wrong system clock produces a wrong
  due date and a wrong `completed_at`.
- The due report is bounded: the default limit is 100 and the maximum is 1,000
  per bucket. If evidence is truncated, `Report#complete?` is false. A caller
  that ignores `complete?` can read a partial answer as a complete one.
- `undatable` receipts (the model is no longer declared) and `unverifiable`
  receipts (the row fails its own digest check) are reported instead of being
  dropped. They still make the report incomplete.

## Operational and platform limits

- SQLite is the local development, demo and test adapter. It has no roles,
  `TRUNCATE` or PostgreSQL trigger functions; its delete trigger covers bulk
  removal, but it does not provide the same operational separation as a
  PostgreSQL deployment. Production is expected to use PostgreSQL.
- The database boundary depends on SQL structure dumps. A deployment that loads
  only `schema.rb` loses the triggers and check constraints. The application
  selects `db/structure.sql` or `db/sqlite_structure.sql` by adapter; an
  explicit `SCHEMA` value overrides that choice and must point at the right
  dump.
- There is no authenticated web endpoint, no operator console, no multi-tenant
  authorization and no audit of who called the service. Callers are trusted
  application code.
- There is no background job integration with the same receipt guarantees, no
  signed export bundle for auditors, and no scheduler that runs erasures.
- The test suite covers model behaviour and the database boundary on SQLite and
  PostgreSQL. It does not include browser/system tests, sustained concurrency,
  large data volumes, disaster recovery or key rotation. See
  [verification](verification.md) for the exact results and gaps.

## What a receipt does and does not prove

A receipt proves that this application, using this declaration set and schema
fingerprint, ran the recorded actions and stored a row whose fingerprint and
HMAC match the configured secret. It does not prove that:

- the declaration was legally correct or complete;
- every copy in every system was erased;
- a backup, replica, snapshot, WAL file or free page no longer contains the
  value;
- the database operator did not alter the schema or forge evidence with the
  secret;
- a retention period satisfies a regulator or a contract.
