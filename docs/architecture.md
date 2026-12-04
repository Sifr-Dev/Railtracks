# Architecture

**English** | [العربية](ar/architecture.md)

Railtracks is a gem with a Rails engine. The root Rails application in this
repository is a dummy host that exercises the engine; a real host adds the gem,
installs the engine migration and configures the retention track. The retention
workflow lives in the gem under `railtracks/app/models/railtracks`. It is called
directly by trusted application code. There is no controller, route or job that
erases a person or writes evidence.

The design has four parts:

1. a declaration set that classifies every column of the models under
   management;
2. a planner that turns the declarations into a frozen, per-subject plan and a
   stable schema fingerprint;
3. an executor that applies the plan in one database transaction;
4. an append-only evidence record that is written in the same transaction.

```text
config/erasure.example.yml
        │
        ▼
Railtracks::Registry ──────────────► Railtracks::SchemaAudit
  validates declarations              compares declared columns with
  parses retention                    loaded model columns
        │
        ├──────────────► Railtracks::SchemaFingerprint
        │                  SHA-256 of the model columns and declarations
        ▼
Railtracks::ErasureExecution
  validates coverage, finds the subject, applies actions
        │
        ▼
Railtracks::ReceiptStore
  canonicalises the outcome, hashes it, signs it, inserts once
        │
        ▼
railtracks_erasure_receipts (append-only, database-enforced)
```

## Declaration model

Declarations are loaded from YAML with `YAML.safe_load_file` and unknown aliases
disabled. Each entry has six keys:

| Key | Type | Meaning |
| --- | --- | --- |
| `model` | String | Loaded class name, for example `User` |
| `column` | String | Database column on that model |
| `category` | String | Operator annotation, for example `contact` |
| `action` | String | `delete`, `pseudonymize` or `retain` |
| `retention` | String | A positive duration: `30 days`, `6 months`, `7 years` |
| `justification` | String or null | Required and non-blank when `action` is `retain` |

`Railtracks::Registry` validates the shape at construction:

- the model must look like a Ruby constant (`/\A[A-Z][A-Za-z0-9_:]*\z/`);
- the column must look like a database identifier;
- the category must be a lowercase token;
- the action must be one of the three known actions;
- the retention period must parse as an integer plus
  `day(s)`, `week(s)`, `month(s)` or `year(s)`, must be positive, and must not
  exceed 100 years;
- a `retain` action must carry a non-blank justification.

`category` is carried into the plan for humans and is not used to choose an
action. The action is always explicit.

The declaration file is a planning contract, not a complete inventory of the
application. Coverage is checked by comparing the declaration set with the
columns of the model classes the caller passes to `SchemaAudit` or to the
executor. `SchemaAudit` reports three findings:

- `unknown_model`: a declared model is not loaded;
- `unknown_column`: a declared column does not exist on the loaded model;
- `undeclared_column`: a real model column has no declaration.

`ErasureExecution#validate!` refuses to write when the target model has any
finding. `AssociationErasureExecution` does the same for every model it is
given before it opens its transaction. A partial declaration therefore fails
closed instead of silently leaving a personal column behind.

## Planner

`Registry#plan(subject:, as_of:)` returns an array of frozen hashes, one per
declaration, with `model`, `column`, `category`, `action`, `subject`,
`retention`, `justification`, and `due_at` when `as_of` is supplied. Planning is
pure: it reads no rows and writes nothing.

The retention due date is `as_of + retention`. `DueForErasure` computes a
receipt's due date as `completed_at + the longest retention declared for the
receipt's model`, because a receipt covers the whole plan. The period comes from
the current declaration set, not from a copy stored in the receipt. A model that
no longer has a declaration makes the receipt `undatable`, which makes the
report incomplete instead of silently due.

`Railtracks::SchemaFingerprint` is the plan identity. It is a SHA-256 digest of
a deterministic JSON payload:

```text
[
  [[model_name, sorted_column_names], ...],
  [[model, column, action, retention], ...]
]
```

Categories and justifications are not in the fingerprint. Two declaration sets
that differ only in prose therefore share a fingerprint, while a change to a
column, action or retention period changes it. A receipt records the
fingerprint of the plan that actually ran, so a reviewer can compare it with the
current declaration set.

The subject token is derived with `Railtracks::SubjectToken`:

```text
railtracks:<HMAC-SHA256(secret, subject_ref) as lowercase hex>
```

A value that already matches the token format is passed through unchanged. This
lets a retried request use either the original subject reference or the token,
and prevents a caller from smuggling a chosen token-shaped string into the
receipt table. The receipt never stores the original subject reference.

## Executor

`Railtracks::ErasureExecution#call(subject_ref, model:)` — where `model:` comes
from `Railtracks.retention.target_model` or an explicit argument — performs these
steps in order:

1. Validate that the target model is loaded and fully declared.
2. Compute the schema fingerprint and a UTC `completed_at` before the write.
3. Open one transaction on the target model.
4. Find the row by `subject_ref`. A missing subject raises before any write.
5. Apply each declaration in the order it appears in the registry:
   - `delete` writes `NULL` to that column;
   - `pseudonymize` writes `erased-<HMAC>` for ordinary columns, or the
     subject token for `subject_ref`;
   - `retain` performs no write.
6. Return a frozen hash with the subject token, model, action outcomes,
   completion time and schema fingerprint.

Writes use `update_columns`, so only the declared column changes. Active Record
callbacks, validations and the automatic `updated_at` touch do not run. This is
deliberate: a plan that says `updated_at` is retained must not move it, and an
unexpected callback must not widen the write. A failure in any later action
raises out of the transaction and rolls back the earlier writes.

`Railtracks::AssociationErasureExecution`, which stays in the demo application,
adds the one supported association workflow, `User has_many :notes`. It
validates the models it is given, opens a transaction, applies the declared
`Note` actions, and calls the base executor for the `User` inside the same
transaction. It has no general association graph discovery. The gem does not
ship an association walker; a host with a different graph writes its own small
adapter.

`Railtracks::RecordedErasureExecution` combines execution and evidence:

1. Derive the subject token and plan fingerprint.
2. If a receipt already exists for that plan key, return it without applying
   actions again.
3. Otherwise open a transaction, execute the plan, and write the receipt in the
   same transaction.

If the receipt cannot be written, the erasure rolls back. If two callers race on
a first request, both apply the same deterministic writes and the unique plan
key keeps exactly one receipt.

## Evidence format

The `railtracks_erasure_receipts` table stores:

| Column | Meaning |
| --- | --- |
| `subject_token` | `railtracks:` plus 64 hex characters |
| `model` | Canonical model name that was erased |
| `schema_fingerprint` | Fingerprint of the plan that ran |
| `idempotency_key` | Unique request key, 8–128 URL-safe characters |
| `actions` | JSON array of `{column, action}` outcomes |
| `completed_at` | UTC completion time, microseconds |
| `fingerprint` | SHA-256 of the canonical payload |
| `signature` | HMAC-SHA256 of the canonical payload |
| `created_at`, `updated_at` | Row write timestamps |

The canonical payload is the only input to both digests:

```json
{
  "domain": "railtracks.erasure-receipt.v1",
  "subject_token": "railtracks:<64 hex>",
  "model": "User",
  "schema_fingerprint": "<64 hex>",
  "actions": [
    { "column": "created_at", "action": "retained" },
    { "column": "email", "action": "pseudonymized" },
    { "column": "name", "action": "deleted" }
  ],
  "completed_at": "2026-12-02T17:42:51.553401Z"
}
```

Actions are sorted by `[column, action]` and their values are strings, so the
payload does not depend on Ruby hash order. Timestamps are truncated to
microseconds so the stored PostgreSQL value and the hashed value are identical
after a round trip.

`ErasureReceipt#verified?(secret)` rebuilds the payload from the stored row,
recomputes both digests, and compares them in constant time. A row changed by
someone who bypassed the database guards fails verification. A query run with
the wrong secret also fails verification.

Two unique indexes enforce identity:

- `(subject_token, model, schema_fingerprint)`: one receipt per executed plan;
- `idempotency_key`: one receipt per request key.

`ReceiptStore` inserts with `ON CONFLICT DO NOTHING` (`insert_all …, unique_by:`)
and returns the stored row on a conflict. It then checks that the existing row
agrees with the request; a disagreement raises `PlanConflict` rather than
overwriting evidence.

The table is append-only at three levels:

- `ErasureReceipt#readonly?` refuses to save a persisted record through Active
  Record;
- unique indexes make duplicate evidence a conflict, not a second row;
- database triggers reject `UPDATE` and `DELETE` for every row. PostgreSQL also
  rejects `TRUNCATE` while the table holds evidence; SQLite has no `TRUNCATE`
  statement, so its delete trigger covers bulk removal.

The triggers and check constraints are part of the database schema, not the
Active Record model. They are kept in `db/structure.sql` for PostgreSQL and
`db/sqlite_structure.sql` for SQLite because `schema.rb` cannot represent them.
In development and test the application selects the matching dump with
`RAILTRACKS_DB_ADAPTER`; production always loads the PostgreSQL dump. An
explicit `SCHEMA` value still wins.

The database also enforces the evidence shape with check constraints: token,
model, fingerprint, signature and idempotency-key formats, plus a JSON-array
check on `actions`. A raw `INSERT` that bypasses the Ruby validation is rejected
by the database.

## Trust boundary

The receipt is integrity evidence for what this application executed. It is not
a legal certificate, and it is not proof against an operator who controls the
database or the secret. Someone who can drop triggers, edit rows and recompute
the HMAC can forge a receipt. The design raises the cost of accidental or
partial erasure and makes silent edits detectable under the stated assumptions;
it does not make the database operator trustworthy by construction.
