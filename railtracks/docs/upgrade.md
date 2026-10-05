# Upgrade

Railtracks follows semantic versioning for its public API. Tracks are opt-in and
are introduced behind an explicit `config.track` call.

## Before upgrading

1. Read `CHANGELOG.md`.
2. Run `bundle update railtracks` (or your pinned version change) in a branch.
3. Run `bin/rails railtracks:install:migrations` and inspect any new migration.
4. Run `bin/rails db:migrate` against a copy of production first.
5. Run the host test suite and the database-boundary checks on every adapter you
   deploy.

## Version policy

| Change | Version |
| --- | --- |
| New track or additive configuration | minor |
| Bug fix, documentation, internal refactor | patch |
| Renamed service, changed receipt payload, changed table | major |

The receipt canonical payload includes `railtracks.erasure-receipt.v1`. A change
to its shape must introduce a new domain version and a verification path for old
receipts; it must not silently invalidate existing evidence.

## Schema changes

The engine migration is copied into the host. Do not edit the host copy after it
has run in production; add a new migration instead.

The receipt table is append-only. A migration that needs to change it must:

- create a new table or column rather than rewriting evidence in place;
- preserve the check constraints, unique indexes and triggers;
- keep the old rows verifiable, or provide an explicit re-signing procedure that
  is documented and audited.

The test suite fails when triggers or indexes disappear from the loaded schema.
Keep `schema_format = :sql` and run those tests against PostgreSQL before
release.

## Secret rotation

There is no key ID or key ring in 0.1.0. To rotate:

1. Keep the old secret available for verification of existing receipts.
2. Introduce the new secret for new receipts only after you have a verification
   path for both.
3. Do not re-sign or rewrite old rows; the table is append-only.

A future release may add a key-ring abstraction. Until then, treat rotation as a
manual, documented operation.

## Rails and Ruby support

0.1.0 is tested on Rails 7.2, 8.0 and 8.1 with Ruby 3.2, 3.3 and 3.4. A Rails or
Ruby version outside that matrix may work, but it is not covered by CI.

## Removing the gem

Because every track is opt-in:

1. Disable the track in `config/initializers/railtracks.rb`.
2. Remove `Railtracks.configure` calls and application references.
3. Keep the receipt table and its triggers if you need the evidence. Dropping
   the table destroys evidence and is not reversible.
4. Remove the gem from the Gemfile only after you have decided what to do with
   the evidence.
