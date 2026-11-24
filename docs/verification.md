# Verification

**English** | [العربية](ar/verification.md)

This page records commands that were actually run and the output that was
actually produced. It is a snapshot, not a permanent guarantee: rerun the
commands in your checkout.

## Environment

| Component | Version |
| --- | --- |
| Ruby | 4.0.10 |
| Rails | 8.1.4.1 |
| SQLite | 3.54.1 (`sqlite3` gem 2.10.2) |
| PostgreSQL | 18.7 |
| Host | Linux x86_64 |

PostgreSQL was a project-local cluster on port 55432 with a Unix socket in
`.local/`, not the system service. SQLite was a file database. Commands were run
through the project's `mise` toolchain and the build lock wrapper; the Ruby
bundle and gem home are outside `/tmp`.

The same suite was also run through the Rails 7.2 and 8.0 matrix gemfiles on the
same Ruby. The final Rails 8.0 run on Ruby 4.0 hit an ActiveRecord 8.0
`json`-column incompatibility (`unknown keyword: quirks_mode`) before any
Railtracks code ran; the CI matrix uses Ruby 3.2–3.4, where that combination is
supported. Rails 7.2 passed locally.

## Migrations

### SQLite

A fresh database was created at a temporary path so no previous schema could
hide a migration error:

```sh
RAILS_ENV=test \
RAILTRACKS_SQLITE_TEST_DATABASE="$TMPDIR/railtracks-verify.sqlite3" \
SCHEMA="$TMPDIR/sqlite_structure_new.sql" \
bin/rails db:create db:migrate
```

Four migrations ran:

```text
== 20261125124839 CreateUsers: migrating ======================================
== 20261125124840 AddSubjectRefToUsers: migrating =============================
== 20261126001726 CreateNotes: migrating ======================================
== 20261204000000 CreateRailtracksErasureReceipts: migrating ==================
-- create_table(:railtracks_erasure_receipts)
-- add_index(... name: "index_railtracks_erasure_receipts_on_plan_key")
-- add_index(... name: "index_railtracks_erasure_receipts_on_idempotency_key")
-- execute("CREATE TRIGGER railtracks_erasure_receipts_row_append_only ...")
-- execute("CREATE TRIGGER railtracks_erasure_receipts_delete_guard ...")
== 20261204000000 CreateRailtracksErasureReceipts: migrated (0.0019s) =========
```

`schema_migrations` contained exactly the four versions above. The generated
SQLite dump matches the committed `db/sqlite_structure.sql` apart from table
ordering and Rails' application annotations.

### PostgreSQL

The same migration path was run against an empty `railtracks_verify` database
with `RAILTRACKS_DB_ADAPTER=postgresql`, a `DATABASE_URL`, and `SCHEMA` pointed
at a temporary dump. The four migrations ran, including both trigger functions,
and `schema_migrations` contained the same four versions. The generated dump
matches the committed `db/structure.sql`.

## Tests

```sh
RAILS_ENV=test RAILTRACKS_DB_ADAPTER=sqlite3 bin/rails db:test:prepare test
```

Run against SQLite:

```text
Running 69 tests in parallel using 16 processes

Finished in 0.319762s, 215.7855 runs/s, 838.1234 assertions/s.
69 runs, 268 assertions, 0 failures, 0 errors, 0 skips
```

Run against PostgreSQL:

```text
Running 69 tests in parallel using 16 processes

Finished in 0.433938s, 159.0089 runs/s, 617.5999 assertions/s.
69 runs, 268 assertions, 0 failures, 0 errors, 0 skips
```

One test prints Minitest's "Test is missing assertions" notice:

```text
Test is missing assertions: `test_the_plan_key_is_enforced_by_the_database,_not_only_by_Ruby`
```

That test probes a database unique index through raw SQL and observes the
driver's `RecordNotUnique` exception. The failure is the assertion; Minitest
does not count a raised `assert_raises`-style probe made through a helper as an
assertion in that file. It is not a skipped test and it is not a silent pass.

Style check:

```text
72 files inspected, no offenses detected
```

Security scan:

```text
Brakeman 8.1.1
Rails Version: 8.1.4.1
Errors: 0
Security Warnings: 0
No warnings found
```

`bin/bundler-audit` reported `No vulnerabilities found`.

## Gem build

```sh
cd railtracks
gem build railtracks.gemspec
```

```text
  Successfully built RubyGem
  Name: railtracks
  Version: 0.1.0
  File: railtracks-0.1.0.gem
```

The built gem contains the engine models, the migration, the install generator
and the documentation. It does not contain the dummy application or its tests.

## Core loop against a real SQLite database

The script `script/core_loop.rb` now resolves the declaration and services
through `Railtracks.retention`. It builds the plan for a new subject, executes
it, writes the receipt and proves that the personal values are gone while the
row survives. It was run against a fresh SQLite database:

```sh
RAILTRACKS_SQLITE_DATABASE="$TMPDIR/railtracks-quickstart.sqlite3" \
bin/rails db:prepare

RAILTRACKS_SQLITE_DATABASE="$TMPDIR/railtracks-quickstart.sqlite3" \
bin/rails runner script/core_loop.rb
```

The output below is the real transcript. `mise` printed a permissions warning
about its own user-level lockfile on every command; that tool noise is omitted.

```text
Declaration
-----------
User.email  category=contact  action=pseudonymize  retention=30 days
User.name  category=contact  action=delete  retention=30 days
User.subject_ref  category=identifier  action=pseudonymize  retention=7 years
User.id  category=identifier  action=retain  retention=7 years
User.created_at  category=metadata  action=retain  retention=7 years
User.updated_at  category=metadata  action=retain  retention=7 years

Plan
----
User.email => pseudonymize (due 2026-07-31T18:18:43Z)
User.name => delete (due 2026-07-31T18:18:43Z)
User.subject_ref => pseudonymize (due 2026-07-31T18:18:43Z)
User.id => retain (due 2026-07-31T18:18:43Z)
User.created_at => retain (due 2026-07-31T18:18:43Z)
User.updated_at => retain (due 2026-07-31T18:18:43Z)
Plan frozen: true

Subject row before erasure
--------------------------
{
  "id": 1,
  "email": "person-497de66f@example.test",
  "name": "Example Person",
  "created_at": "2025-06-10 18:18:43 UTC",
  "updated_at": "2025-06-10 18:18:43 UTC",
  "subject_ref": "demo-cf3c4f85dda01452"
}

Evidence record
---------------
{
  "id": 1,
  "subject_token": "railtracks:6346998cb01453910b9c784fba7a709ef7805c0143d329c519267a9d7a7d3768",
  "model": "User",
  "schema_fingerprint": "c70ef6d055fa401aaa94df915be36bb6e93a51f4124d8946e815407b73a9e0b0",
  "idempotency_key": "demo-7b607e46e8c893c3",
  "actions": [
    {
      "column": "created_at",
      "action": "retained"
    },
    {
      "column": "email",
      "action": "pseudonymized"
    },
    {
      "column": "id",
      "action": "retained"
    },
    {
      "column": "name",
      "action": "deleted"
    },
    {
      "column": "subject_ref",
      "action": "pseudonymized"
    },
    {
      "column": "updated_at",
      "action": "retained"
    }
  ],
  "completed_at": "2025-06-10T18:18:43.962Z",
  "fingerprint": "0ab5e9e4a6328705a872edec41be4bbbf471a27343f2c3867b27f4b9e98b7d14",
  "signature": "fb272323682ea1b3719b15513cb9143b1d33799d15e419a33338867f62699009"
}

Subject row after erasure
-------------------------
{
  "id": 1,
  "email": "erased-a7fd0181023828990a2e6d1c14d6a0aca178d196af9d03965a7a6c2ce554b0a1",
  "name": null,
  "created_at": "2025-06-10 18:18:43 UTC",
  "updated_at": "2025-06-10 18:18:43 UTC",
  "subject_ref": "railtracks:6346998cb01453910b9c784fba7a709ef7805c0143d329c519267a9d7a7d3768"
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

What this transcript proves:

- the plan is frozen and the declared actions are explicit;
- the original email and name are absent from the row and from the table;
- the primary key and both retained timestamps are unchanged;
- the stored receipt verifies against the secret used to create it;
- the receipt survives after the erasure, because it is the evidence.

The JSON rendering above truncates the completion timestamp to milliseconds.
The stored value and the signed payload use microseconds; `ReceiptStore` floors
the time before hashing so the two never diverge.

## What is not covered

- **No legal or compliance certification.** The tests check code and database
  behaviour, not whether a declaration satisfies a law or a regulator.
- **No backup, replica or filesystem erasure.** A receipt covers the rows this
  application changed. It does not prove that a backup, replica, snapshot,
  WAL file, free page or third-party system has no copy.
- **No storage-level scrubbing.** SQLite may keep old bytes in free pages or in
  a write-ahead log; PostgreSQL may keep old tuple versions until vacuum. The
  demo proves the current row no longer returns the value through SQL, not that
  every physical page was overwritten.
- **No concurrency stress test.** The unique plan key and idempotency key are
  tested, but the test suite does not run a sustained race between many
  executors.
- **No arbitrary association graph.** Only the declared `User has_many :notes`
  workflow is implemented, and it stays in the demo application.
- **No ActiveStorage, external API or background-job adapter.**
- **No web surface.** There is no route to erase, read or delete receipts, so
  there is no authenticated endpoint to test.
- **No key rotation.** Receipts signed with a previous secret fail verification
  unless that secret is still available.
- **No performance or scale benchmark.** The suite uses small fixtures.
- **CI matrix not executed in this local run.** Rails 7.2 and 8.1 passed
  locally; Rails 8.0 on Ruby 4.0 hit the ActiveRecord 8.0 `json` limitation
  described above. The GitHub Actions matrix covers Ruby 3.2–3.4.

