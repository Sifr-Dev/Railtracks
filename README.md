<p align="center"><img src="assets/negative-mark.svg" alt="Negative" width="72" height="72"></p>

# Railtracks

**Rails retention planning and verifiable erasure evidence — a technical control, not legal advice.**

**English** | [العربية](README.ar.md)

[![Ruby](https://img.shields.io/badge/RUBY-4.0-cc342d?style=for-the-badge&logo=ruby&logoColor=white&labelColor=1b1f27)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/RAILS-8.1-cc0000?style=for-the-badge&logo=rubyonrails&logoColor=white&labelColor=1b1f27)](https://rubyonrails.org/)
[![PostgreSQL](https://img.shields.io/badge/POSTGRESQL-18-4169e1?style=for-the-badge&logo=postgresql&logoColor=white&labelColor=1b1f27)](https://www.postgresql.org/)
[![CI](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml)

## What it is

Railtracks is a Rails application for declaring which model fields contain
personal data, what should happen to them, and why anything is retained. It
turns a validated declaration into an immutable erasure plan keyed by a
pseudonymous subject token, executes delete/pseudonymize/retain actions in one
transaction, and stores append-only, HMAC-verified receipts. Unknown or
malformed declarations fail closed.

## Current capabilities

- **Validated, immutable erasure plans.** Delete, pseudonymize and retain are
  explicit actions; retained data requires a justification.
  Proof: `app/models/railtracks/registry.rb`,
  `test/models/railtracks/registry_test.rb` (`builds an immutable action plan for a
  subject`, `requires an explicit justification for retained data`).
- **Schema coverage audit** comparing declared fields with actual model columns
  and reporting unknown declarations and undeclared columns.
  Proof: `app/models/railtracks/schema_audit.rb`,
  `test/models/railtracks/schema_audit_test.rb`.
- **Transactional erasure execution** that requires full target-model coverage,
  applies actions in one PostgreSQL transaction, and returns a receipt with an
  HMAC subject token, action outcomes, UTC timestamp and schema fingerprint.
  Proof: `app/models/railtracks/erasure_execution.rb`,
  `test/models/railtracks/erasure_execution_test.rb` (including rollback on a
  later write failure).
- **Bounded association erasure** for the explicitly declared
  `User has_many :notes` relationship, with both schemas required before any
  write. Proof: `app/models/railtracks/association_erasure_execution.rb`,
  `test/models/railtracks/association_erasure_execution_test.rb`.
- **Append-only receipt storage with database-enforced immutability.** Triggers
  reject updates, deletes and truncation; unique idempotency keys converge
  duplicate requests on the first evidence row.
  Proof: `app/models/railtracks/receipt_store.rb`,
  `test/models/railtracks/erasure_receipt_integrity_test.rb`,
  `test/models/railtracks/receipt_store_test.rb`.
- **Retention due dates from the longest declared period**, with exact boundary
  behaviour and a bounded query limit.
  Proof: `app/models/railtracks/retention_period.rb`,
  `app/models/railtracks/due_for_erasure.rb`,
  `test/models/railtracks/due_for_erasure_test.rb`.
- **Fail-closed due reports** with three explicit buckets: due entries,
  undatable receipts whose model is no longer declared, and unverifiable
  receipts that fail their own HMAC/fingerprint check. `Report#complete?` is
  false whenever evidence was skipped or truncated.
  Proof: `app/models/railtracks/due_for_erasure.rb`,
  `test/models/railtracks/due_for_erasure_test.rb`.
- **No route that erases, reads or deletes receipts.** The workflow is a
  trusted service-level API. Proof:
  `test/models/railtracks/erasure_receipt_integrity_test.rb`
  (`there is no route that erases, reads, or deletes receipts`),
  `config/routes.rb`.

## Quick start

Requirements: Ruby 4.0.10 and PostgreSQL 18, both pinned here through `mise`
and Bundler. Development and test use a project-local cluster on port 55432,
not the system service.

```sh
git clone https://github.com/Sifr-Dev/Railtracks.git
cd Railtracks
mise install --locked
mise exec -- bundle install

mkdir -p .local
initdb -D "$PWD/.local/pgdata" --encoding=UTF8 --locale=C.UTF-8 --auth=trust
pg_ctl -D "$PWD/.local/pgdata" -o "-p 55432 -k $PWD/.local" -l "$PWD/.local/pg.log" start
createdb -h "$PWD/.local" -p 55432 railtracks_development
createdb -h "$PWD/.local" -p 55432 railtracks_test
createdb -h "$PWD/.local" -p 55432 railtracks_queue
mise exec -- bin/rails db:prepare
```

Stop the local server when finished:

```sh
pg_ctl -D "$PWD/.local/pgdata" stop
```

`config/master.key` and `.local/` are not committed. The local cluster uses
trust authentication on a private Unix socket only.

### Upgrading from an earlier identity

This project was renamed to Railtracks with no compatibility aliases. The Ruby
namespace, receipt domain, subject-token prefix, PostgreSQL guard function names
and database names all changed, so an existing database cannot be reused as-is.
Recreate the databases under the new names
(`railtracks_development`, `railtracks_test`, `railtracks_queue`) and rerun
`bin/rails db:prepare`.

Receipts written with the old subject-token prefix are rejected by the new
format check. Export any rows you must preserve before recreating the database;
an in-place rename migration is deliberately not provided because the prefix is
part of the signed evidence and cannot be rewritten without re-signing it.

## Verification

Executed on 2025-01-06 on Linux x86-64 with Ruby 4.0.10, Rails 8.1.4.1 and
PostgreSQL 18.7:

```sh
mise exec -- bin/rails test
mise exec -- bin/rubocop
bundle exec brakeman --quiet --no-pager --exit-on-warn --exit-on-error
```

Observed:

- `bin/rails test`: **53 runs, 201 assertions, 0 failures, 0 errors, 0 skips**.
  One existing test is flagged by Minitest as missing assertions; it exercises a
  database trigger and asserts through SQL failures rather than Minitest
  assertions.
- `bin/rubocop`: 53 files inspected, 0 offenses.
- Brakeman: 0 security warnings, 0 errors.
- `bin/brakeman` itself prepends `--ensure-latest`, and its update check cannot
  reach the network on this host; the scan above was run through
  `bundle exec brakeman` to bypass only the version check. CI uses the wrapper.

## Architecture

```text
app/models/railtracks
  registry.rb                     declaration validation and plan construction
  retention_period.rb             bounded duration parsing and due dates
  schema_audit.rb                 declared-vs-actual column coverage
  schema_fingerprint.rb           stable plan/schema digest
  subject_token.rb                HMAC pseudonymous subject identifiers
  erasure_execution.rb            transactional delete/pseudonymize/retain
  association_erasure_execution.rb  bounded User -> notes workflow
  erasure_receipt.rb              append-only evidence record
  receipt_store.rb                idempotent receipt persistence
  recorded_erasure_execution.rb   execution + receipt in one call
  due_for_erasure.rb              fail-closed retention report
config/erasure.example.yml        declaration format example
test/models/railtracks            model and database-integrity suites
```

## Benchmarks

No benchmark is published. This is a correctness- and evidence-oriented
workflow; throughput has not been measured or claimed.

## Limitations

- The registry validates declarations but does not prove complete schema
  coverage on its own; `SchemaAudit` reports gaps and execution refuses partial
  target coverage.
- Association erasure is deliberately limited to one declared
  `User has_many :notes` workflow. Arbitrary association discovery is not
  implemented.
- ActiveStorage attachment erasure and background job processing are not
  implemented.
- There is no compliance certificate and no legal advice; the output is
  technical evidence.
- There is no authenticated web endpoint for erasure, by design.
- A receipt proves what this system executed and recorded; it does not prove a
  downstream backup, replica or third-party system erased its copy.
- Retention periods are derived from declarations; a missing or undatable model
  makes the report incomplete rather than silently due.
- Secret rotation invalidates verification of receipts created with the old
  secret unless the old key is retained.

## Roadmap (NOT IMPLEMENTED)

- Declared association graphs beyond the single bounded workflow.
- ActiveStorage and external-system erasure adapters.
- Background execution with the same receipt guarantees.
- A signed, exportable evidence bundle for auditors.
- Key-rotation support that keeps historical receipts verifiable.
- Multi-tenant authorization and an authenticated operator surface.

## License

**No licence is granted.** This repository has no `LICENSE` file and no other
statement — metadata, badge, release note or package manifest — grants reuse
rights. All rights are reserved by the copyright holder: copying, modifying,
redistributing or sublicensing this code needs written permission. In
particular, this project is not MIT-licensed even if a directory listing,
scanner or aggregator shows it as such.
