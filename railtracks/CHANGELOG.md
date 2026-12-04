# Changelog

## [0.1.0] - 2026-12-04

### Added

- Rails engine with an opt-in track configuration. Nothing is enabled by
  default; `Railtracks.configure` validates the retention registry, receipt
  secret, model classes and target model at boot.
- `Railtracks.retention`, a configured accessor for the retention services
  (`store`, `execution`, `recorded_execution`, `due_for_erasure`).
- Install generator (`railtracks:install`) and the engine migration for
  `railtracks_erasure_receipts` with adapter-aware check constraints, unique
  indexes and append-only triggers for SQLite and PostgreSQL.
- Gem-owned `Railtracks::ApplicationRecord`; `Railtracks::ErasureReceipt`
  inherits from it and uses the prefixed table.
- Gem-owned `ReceiptStore`, `ErasureExecution`, `RecordedErasureExecution` and
  `DueForErasure`. None of them default to a demo model: the target model comes
  from `target_model` or an explicit `model:` argument.
- Documentation: install, configuration, security model, limits, upgrade and
  migration from the demo application.
- CI matrix for Rails 7.2, 8.0 and 8.1 with Ruby 3.2, 3.3 and 3.4 on SQLite,
  plus a PostgreSQL leg. Brakeman, bundler-audit and RuboCop jobs remain.

### Changed

- The root Rails application is now the dummy/test host for the gem. It keeps
  `User` and `Note`, points at the gem with a path dependency and runs the
  retention tests through the engine.
- The demo's `AssociationErasureExecution` stays in the host as a concrete
  `User has_notes` adapter.

### Removed

- Duplicate retention domain objects from `app/models/railtracks`.
- The demo's `erasure_receipts` migration in favour of the engine migration and
  the prefixed table.

## [Unreleased]

- Planned: tenancy, audit, outbox and contracts tracks.
