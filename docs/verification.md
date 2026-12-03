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
== 20261126043500 CreateErasureReceipts: migrating ============================
-- execute("CREATE TRIGGER erasure_receipts_row_append_only ...")
-- execute("CREATE TRIGGER erasure_receipts_delete_guard ...")
== 20261126043500 CreateErasureReceipts: migrated (0.0012s) ===================
```

`schema_migrations` contained exactly the four versions above. The generated
SQLite dump matches the committed `db/sqlite_structure.sql` apart from table
ordering and Rails' application annotations.

### PostgreSQL

The same migration path was run against an empty `railtracks_test` database with
`RAILTRACKS_DB_ADAPTER=postgresql` and `SCHEMA` pointed at a temporary dump. The
four migrations ran, including the two trigger functions, and `schema_migrations`
contained the same four versions. This run also exposed a stale committed
`db/structure.sql`: it recorded a migration version with no file and a redundant
named `NOT NULL` constraint. Both were removed so the dump matches a database
built from the migrations.

## Tests

```sh
RAILS_ENV=test RAILTRACKS_DB_ADAPTER=sqlite3 bin/rails db:test:prepare test
```

Run against SQLite:

```text
Running 54 tests in parallel using 16 processes

Finished in 0.304525s, 177.3255 runs/s, 666.6124 assertions/s.
54 runs, 203 assertions, 0 failures, 0 errors, 0 skips
```

Run against PostgreSQL:

```text
Running 54 tests in parallel using 16 processes

Finished in 0.409950s, 131.7233 runs/s, 495.1821 assertions/s.
54 runs, 203 assertions, 0 failures, 0 errors, 0 skips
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
Inspecting 54 files
......................................................
54 files inspected, no offenses detected
```

Security scan:

```text
Brakeman 8.1.1
Rails Version: 8.1.4.1
Errors: 0
Security Warnings: 0
No warnings found
```

## Core loop against a real SQLite database

The script `script/core_loop.rb` loads `config/erasure.demo.yml`, builds the
plan for a new subject, executes it, writes the receipt and proves that the
personal values are gone while the row survives. It was run against a fresh
SQLite database:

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
User.email => pseudonymize (due 2027-01-01T17:42:51Z)
User.name => delete (due 2027-01-01T17:42:51Z)
User.subject_ref => pseudonymize (due 2033-11-30T17:42:51Z)
User.id => retain (due 2033-11-30T17:42:51Z)
User.created_at => retain (due 2033-11-30T17:42:51Z)
User.updated_at => retain (due 2033-11-30T17:42:51Z)
Plan frozen: true

Subject row before erasure
--------------------------
{
  "id": 1,
  "email": "person-dd484f26@example.test",
  "name": "Example Person",
  "created_at": "2026-12-02 17:42:51 UTC",
  "updated_at": "2026-12-02 17:42:51 UTC",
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
  "completed_at": "2026-12-02T17:42:51.553Z",
  "fingerprint": "3f24d5c07eee7780f95226d77c284559245a091c34f7bb3ee3805e54fc21f766",
  "signature": "a83fea836c7412881b941af32fba1103789a5f075eae0adfa95201d479853bd2"
}

Subject row after erasure
-------------------------
{
  "id": 1,
  "email": "erased-5ed85fb5651e5daf9a748b8ea9728fc960b49efe8c37e34086712088f78490f9",
  "name": null,
  "created_at": "2026-12-02 17:42:51 UTC",
  "updated_at": "2026-12-02 17:42:51 UTC",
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
  workflow is implemented.
- **No ActiveStorage, external API or background-job adapter.**
- **No web surface.** There is no route to erase, read or delete receipts, so
  there is no authenticated endpoint to test.
- **No key rotation.** Receipts signed with a previous secret fail verification
  unless that secret is still available.
- **No performance or scale benchmark.** The suite uses small fixtures.
