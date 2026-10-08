# Limits

Railtracks is a technical control, not legal advice. It produces evidence about
what a specific Rails application executed against a specific database. It does
not decide whether a declaration, retention period or erasure is lawful.

## Scope of a declaration

- Coverage is checked only against the model classes passed to `SchemaAudit`,
  `ErasureExecution` or the demo association adapter. A model that is never
  passed is invisible to the audit. Declaring every column of `User` does not
  prove that `Invoice`, `AuditLog`, a sibling service or a warehouse was
  considered.
- The declaration set is human input. A field classified as `retain` without a
  good reason, or a personal field omitted from the model list, produces
  internally consistent evidence for the wrong plan.
- `category` is an annotation. It does not enforce a policy and is not part of
  the schema fingerprint.
- Execution covers one target model at a time. The gem does not discover
  association graphs, polymorphic relations, join tables or denormalised copies.
  `AssociationErasureExecution` in the demo application is a concrete adapter
  for `User has_many :notes`, not a generic graph walker.

## What erasure means here

- `delete` writes `NULL` to the declared column. It does not delete the row.
  Other columns, the primary key and any undeclared data remain.
- `pseudonymize` writes a deterministic value derived from the secret and the
  row. It removes the original value from the current row, but the result is a
  stable identifier: the same input produces the same output, so it can be
  linked across runs by anyone who can compute it. It is pseudonymisation, not
  anonymisation.
- SQLite may retain old bytes in free pages or a write-ahead log. PostgreSQL
  keeps old tuple versions until vacuum. Filesystem snapshots, backups, binary
  logs and replicas are outside this application. The SQL row no longer returns
  the value; that is not physical media sanitisation.
- No ActiveStorage attachment, external API, search index, cache, queue payload
  or third-party processor is erased. Those need separate adapters and separate
  evidence.
- `DueForErasure` reports due receipts; it does not erase anything and does not
  schedule work.

## Integrity and trust

- The HMAC detects a changed row only if the verifier has the secret. Someone
  who controls the database can drop triggers, edit rows and recompute the HMAC.
  The receipt is tamper-evident under the stated secret and database
  assumptions, not tamper-proof against a privileged operator.
- The triggers are database objects. A migration, a superuser or a
  `DROP TRIGGER` can remove them.
- `readonly?` and the model validations are application guards. Raw SQL and
  direct database access are governed by database constraints and triggers.
- Secret rotation invalidates receipts created with the old secret. There is no
  key ID, key ring or historical verification path.
- The secret is supplied by the caller. Railtracks does not provide a KMS, HSM,
  envelope encryption or secret storage.
- Receipts store model and column names and action outcomes. They do not store
  field values or the original subject reference, but column names can reveal
  schema structure.

## Retention semantics

- Durations are fixed seconds: one month is 30 days, one year is 365 days. They
  are not calendar months or years, and leap days are not modelled.
- A due date is computed from the current declaration set, not from a copy in
  the receipt. Changing a retention period changes future answers for existing
  receipts. Comparing the receipt's schema fingerprint with the current
  fingerprint is a manual step.
- The clock is the application's clock. A wrong system clock produces a wrong
  due date and a wrong `completed_at`.
- The due report is bounded: the default limit is 100 and the maximum is 1,000
  per bucket. If evidence is truncated, `Report#complete?` is false.
- `undatable` receipts (the model is no longer declared) and `unverifiable`
  receipts (the row fails its own digest check) are reported instead of being
  dropped. They still make the report incomplete.

## Platform limits

- SQLite is the local development, demo and test adapter. It has no roles,
  `TRUNCATE` or PostgreSQL trigger functions; its delete trigger covers bulk
  removal, but it does not provide the same operational separation as a
  PostgreSQL deployment.
- The database boundary depends on SQL structure dumps. A deployment that loads
  only `schema.rb` loses the triggers and check constraints.
- There is no authenticated web endpoint, operator console, multi-tenant
  authorization or audit of who called the service.
- There is no background job integration with the same receipt guarantees, no
  signed export bundle and no scheduler that runs erasures.
- The tests cover model behaviour and the database boundary on SQLite and
  PostgreSQL. They do not include sustained concurrency, large data volumes,
  disaster recovery or key rotation.
