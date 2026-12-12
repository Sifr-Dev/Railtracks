<p align="center"><img src="assets/brand/product.svg" alt="Railtracks" width="64" height="64"></p>

# Railtracks

**English** | [العربية](README.ar.md)

[![Ruby](https://img.shields.io/badge/RUBY-3.2--3.4-cc342d?style=for-the-badge&logo=ruby&logoColor=white&labelColor=1b1f27)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/RAILS-7.2--8.1-cc0000?style=for-the-badge&logo=rubyonrails&logoColor=white&labelColor=1b1f27)](https://rubyonrails.org/)
[![SQLite](https://img.shields.io/badge/SQLITE-3.54-003b57?style=for-the-badge&logo=sqlite&logoColor=white&labelColor=1b1f27)](https://www.sqlite.org/)
[![PostgreSQL](https://img.shields.io/badge/POSTGRESQL-18-4169e1?style=for-the-badge&logo=postgresql&logoColor=white&labelColor=1b1f27)](https://www.postgresql.org/)
[![CI](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml)

Retention planning and verifiable erasure evidence for Rails. This is a
technical control, not legal advice.

The framework is a Rails engine gem. Its only runtime dependencies are
`activerecord` and `railties`. The Rails application in this repository is a
minimal dummy host: it exists solely to prove the framework's claims against a
real Active Record model on SQLite and PostgreSQL. It has no web UI, no asset
pipeline, no background jobs, no mail and no system tests.

You declare which model columns hold personal data, what must happen to each
one, and why anything is retained. Railtracks validates that declaration against
the real model columns, builds a frozen erasure plan for one subject, applies it
in a single database transaction, and stores a tamper-evident receipt. The
receipt is HMAC-signed and append-only: database triggers reject updates,
deletes and, on PostgreSQL, truncation. Unknown, incomplete or malformed
declarations fail closed before a write.

## What it does

- **Declares personal data explicitly.** Every column of a managed model must
  have an action: `delete`, `pseudonymize` or `retain`. Retention needs a
  written justification.
- **Audits schema coverage.** `SchemaAudit` compares declarations with the
  columns of the loaded model classes and reports unknown models, unknown
  columns and undeclared columns.
- **Builds a frozen plan.** The plan records the action, category, retention and
  due date for each column. `SchemaFingerprint` turns the model columns and
  declarations into a stable SHA-256 identity.
- **Executes transactionally.** The executor finds the subject by reference,
  changes only the declared columns, and rolls the whole plan back if any action
  fails. Retained columns are not touched.
- **Records evidence.** A receipt stores the pseudonymous subject token, model,
  schema fingerprint, action outcomes, UTC completion time, a SHA-256
  fingerprint and an HMAC-SHA256 signature. It never stores the original
  subject reference or any field value.
- **Enforces append-only storage.** Unique plan and idempotency keys prevent
  duplicate evidence, Active Record refuses to update a persisted receipt, and
  database triggers reject row `UPDATE` and `DELETE` (plus `TRUNCATE` when the
  PostgreSQL table holds evidence).
- **Reports due work without hiding gaps.** `DueForErasure` separates due
  receipts from undatable and unverifiable ones; `Report#complete?` is false
  whenever evidence was skipped or truncated.
- **Has no erasure web route.** The workflow is an internal service API for
  trusted application code.

## The dummy host

The repository root is a Rails application only because a Rails engine needs a
host to prove itself. It contains two demo models (`User`, `Note`), the
retention declaration, and the tests. Everything a generated Rails app carries
that the framework does not need has been removed: web controllers, views,
assets, Puma, propshaft, Active Storage, Action Mailer, Active Job, Action
Cable, system tests and their dependencies.

The gem itself declares only:

```
activerecord >= 7.2
railties     >= 7.2
```

## Requirements

- Ruby 3.2–3.4 and Rails 7.2–8.1. CI runs the full matrix; the local demo pins
  Ruby 4.0.10 and Rails 8.1 through `mise`.
- SQLite for local development, the demo and the test suite.
- PostgreSQL 18 for a deployed evidence store. CI also runs the test suite
  against PostgreSQL.

## Install

The root application in this repository is the gem's dummy host. In a real
Rails application:

```ruby
# Gemfile
gem "railtracks"
```

```sh
bin/rails generate railtracks:install
bin/rails railtracks:install:migrations
bin/rails db:migrate
```

To work on the gem from this checkout:

```sh
git clone https://github.com/Sifr-Dev/Railtracks.git
cd Railtracks
mise install --locked
mise exec -- bundle install
```

The full install, upgrade and migration guides live in
[`railtracks/README.md`](railtracks/README.md) and
[`railtracks/docs/`](railtracks/docs/).

## Quick start

The default adapter is SQLite. This creates `storage/development.sqlite3` and
runs the whole loop: validate the demo declaration, build the plan, erase one
subject, write the receipt, and verify the result.

```sh
mise exec -- bin/rails db:prepare
mise exec -- bin/rails runner script/core_loop.rb
```

This is the actual output of that run on 2025-02-25 (the full transcript is in
[`docs/verification.md`](docs/verification.md)):

```text
Subject row before erasure
--------------------------
{
  "id": 1,
  "email": "person-dd484f26@example.test",
  "name": "Example Person",
  "created_at": "2025-02-25 17:42:51 UTC",
  "updated_at": "2025-02-25 17:42:51 UTC",
  "subject_ref": "demo-6a0d2c88ce41ed41"
}

Evidence record
---------------
{
  "id": 1,
  "subject_token": "railtracks:1bdca5bd751839c163e7c52ebcf3b70c581c8f2ede625b33fb60a878134b9467",
  "model": "User",
  "schema_fingerprint": "7a5fcd2865c54870cb50e0acb18d883b082b5b80d303799c09d21d8515ff2807",
  "idempotency_key": "demo-6fb5d69c2dceb44d",
  "actions": [
    { "column": "created_at", "action": "retained" },
    { "column": "email", "action": "pseudonymized" },
    { "column": "id", "action": "retained" },
    { "column": "name", "action": "deleted" },
    { "column": "subject_ref", "action": "pseudonymized" },
    { "column": "updated_at", "action": "retained" }
  ],
  "completed_at": "2025-02-25T17:42:51.553Z",
  "fingerprint": "3f24d5c07eee7780f95226d77c284559245a091c34f7bb3ee3805e54fc21f766",
  "signature": "a83fea836c7412881b941af32fba1103789a5f075eae0adfa95201d479853bd2"
}

Subject row after erasure
-------------------------
{
  "id": 1,
  "email": "erased-5ed85fb5651e5daf9a748b8ea9728fc960b49efe8c37e34086712088f78490f9",
  "name": null,
  "created_at": "2025-02-25 17:42:51 UTC",
  "updated_at": "2025-02-25 17:42:51 UTC",
  "subject_ref": "railtracks:1bdca5bd751839c163e7c52ebcf3b70c581c8f2ede625b33fb60a878134b9467"
}

Verification
------------
original email absent from the row         true
original name absent from the row          true
original email absent from the table       true
original name absent from the table        true
row id preserved                           true
created_at preserved                       true
retained columns unchanged                 true
receipt verifies against the secret        true
receipt is still stored                    true
evidence row count                         1
Core loop verified.
```

The original values are gone from the row and from the table; the row survives
with its primary key and retained timestamps; the stored receipt verifies
against the secret that signed it. Nothing in the receipt contains the original
email, name or subject reference.

To use another SQLite file or a PostgreSQL database:

```sh
RAILTRACKS_SQLITE_DATABASE=/path/to/railtracks.sqlite3 mise exec -- bin/rails db:prepare

RAILTRACKS_DB_ADAPTER=postgresql mise exec -- bin/rails db:prepare
```

PostgreSQL connection settings are `RAILTRACKS_DB_HOST`, `RAILTRACKS_DB_PORT`,
`RAILTRACKS_DB_USER` and `RAILTRACKS_DB_PASSWORD`. A project-local cluster on
port 55432 is supported; production is expected to supply its own database.

## Declaration format

The declaration is YAML with a top-level `declarations` list. Every column of a
model under management must appear.

```yaml
declarations:
  - model: User
    column: email
    category: contact
    action: pseudonymize
    retention: 30 days

  - model: User
    column: name
    category: contact
    action: delete
    retention: 30 days

  - model: User
    column: id
    category: identifier
    action: retain
    retention: 7 years
    justification: Primary key required to keep the audit row linkable

  - model: User
    column: created_at
    category: metadata
    action: retain
    retention: 7 years
    justification: Audit timestamp

  - model: User
    column: updated_at
    category: metadata
    action: retain
    retention: 7 years
    justification: Audit timestamp
```

| Key | Accepted values |
| --- | --- |
| `model` | A loaded Ruby class name such as `User` |
| `column` | A real database column on that model |
| `category` | A lowercase annotation such as `contact` or `identifier` |
| `action` | `delete`, `pseudonymize` or `retain` |
| `retention` | A positive number plus `day(s)`, `week(s)`, `month(s)` or `year(s)`, at most 100 years |
| `justification` | Required and non-blank when the action is `retain` |

A full example is in [`config/erasure.example.yml`](config/erasure.example.yml);
the demo declaration used by the quick start is
[`config/erasure.demo.yml`](config/erasure.demo.yml).

Validation happens when `Railtracks::Registry` is constructed. Bad model names,
unknown actions, unparseable durations and unjustified retention raise
`Railtracks::Registry::InvalidDeclaration` or
`RetentionJustificationRequired`. Coverage is checked separately by
`SchemaAudit`; execution refuses a target model with an unknown or undeclared
column.

## Using the API

Configure the retention track once during boot:

```ruby
# config/initializers/railtracks.rb
Railtracks.configure do |config|
  config.track :retention do |retention|
    retention.receipt_secret = Rails.application.credentials.railtracks_secret
    retention.registry = Railtracks::Registry.from_yaml(Rails.root.join("config/railtracks.yml"))
    retention.model_classes = [ User, Note ]
    retention.target_model = User
  end
end
```

Then call the configured services. There is no hardcoded target model:

```ruby
receipt = Railtracks.retention.recorded_execution.call(
  "subject-123",
  idempotency_key: "request-2025-02-25-0001"
)

receipt.verified?(Railtracks.retention.receipt_secret)  # => true
receipt.actions  # => [{"column" => "email", "action" => "pseudonymized"}, ...]
```

`RecordedErasureExecution` runs the plan and writes the receipt in one
transaction. If the receipt cannot be written, the erasure is rolled back. A
repeat call with the same subject, model and schema fingerprint returns the
existing receipt instead of erasing again.

Planning and auditing do not write:

```ruby
registry = Railtracks.retention.registry
registry.plan(subject: "subject-123", as_of: Time.now.utc).each do |entry|
  puts "#{entry[:model]}.#{entry[:column]} => #{entry[:action]} (due #{entry[:due_at]})"
end

findings = Railtracks::SchemaAudit.new(registry, [ User, Note ]).findings
findings.each { |finding| puts "#{finding.kind}: #{finding.message}" }
```

Due work is reported from stored receipts, not from live rows:

```ruby
report = Railtracks.retention.due_for_erasure.call(limit: 100)
abort "incomplete evidence" unless report.complete?
report.entries.each { |entry| puts "#{entry.subject_token} due #{entry.due_at}" }
```

## Evidence record

The `railtracks_erasure_receipts` table stores `subject_token`, `model`,
`schema_fingerprint`, `idempotency_key`, `actions`, `completed_at`, `fingerprint`
and `signature`. The canonical payload is:

```json
{
  "domain": "railtracks.erasure-receipt.v1",
  "subject_token": "railtracks:<64 hex>",
  "model": "User",
  "schema_fingerprint": "<64 hex>",
  "actions": [{ "column": "email", "action": "pseudonymized" }],
  "completed_at": "2025-02-25T17:42:51.553401Z"
}
```

`fingerprint` is SHA-256 of that JSON and `signature` is HMAC-SHA256 of the same
JSON. Verification recomputes both from the stored row in constant time. The
append-only boundary is enforced by the database, not only by Ruby. See
[`docs/architecture.md`](docs/architecture.md) for the full model.

## Verification

```sh
mise exec -- bin/rails test
mise exec -- bin/rubocop
```

Results on 2025-02-25, with Ruby 4.0.10 and Rails 8.1.4.1:

- SQLite: **69 runs, 268 assertions, 0 failures, 0 errors, 0 skips**.
- PostgreSQL: **69 runs, 268 assertions, 0 failures, 0 errors, 0 skips**.
- RuboCop: **72 files inspected, no offenses detected**.
- Brakeman 8.1.1: **0 security warnings, 0 errors**.
- A fresh SQLite database ran all four migrations, including both append-only
  triggers. A fresh PostgreSQL database did the same.
- Minitest prints one "Test is missing assertions" notice for a test that
  probes a unique index through raw SQL and asserts on the raised
  `RecordNotUnique`; it is not a skipped or silently passing test.

The full transcript, the migration output and the gaps are in
[`docs/verification.md`](docs/verification.md).

## What it does not do

- Erase backups, replicas, snapshots, WAL files, free pages or third-party
  systems.
- Overwrite physical storage or provide media sanitisation.
- Discover arbitrary associations, polymorphic relations, join tables or
  denormalised copies.
- Erase ActiveStorage attachments, search indexes, caches or queue payloads.
- Run erasures in a background job with the same receipt guarantees.
- Export a signed evidence bundle for an auditor.
- Rotate keys while keeping historical receipts verifiable.
- Provide an authenticated operator surface or multi-tenant authorization.
- Decide whether a declaration or retention period is lawful. It is a technical
  control, not legal advice.

## Limits

The short version: a receipt proves what this application executed and recorded.
It does not prove that every copy is gone. Coverage is limited to the model
classes and associations you give it; a declaration can be complete and still
wrong; `delete` sets a column to `NULL` rather than deleting the row; the HMAC
depends on a secret and a trustworthy database operator; and retention is fixed
duration arithmetic, not a legal calendar.

Read [`docs/limits.md`](docs/limits.md) before relying on the output.

## Documentation

- [`docs/architecture.md`](docs/architecture.md): declarations, planner, executor,
  evidence format and trust boundary.
- [`docs/verification.md`](docs/verification.md): commands, real output and what
  is not covered.
- [`docs/limits.md`](docs/limits.md): scope, storage and integrity limits.
- [`docs/ar/`](docs/ar/): the same deep documents in Arabic.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/railtracks/">Railtracks</a> · part of <a href="https://sifr.is-a.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## License

MIT. See [`LICENSE`](LICENSE).

Copyright (c) 2026 Mohamed Salahy
