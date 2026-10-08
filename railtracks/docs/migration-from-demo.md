# Migrating from the demo application

Before 0.1.0 the retention track lived directly in the demonstration
application:

- `app/models/railtracks/*.rb` defined the domain objects and services;
- the table was `erasure_receipts`;
- the receipt model inherited from the application's `ApplicationRecord`;
- `ErasureExecution` defaulted to `User`.

0.1.0 moves that code into the gem:

| Before (demo application) | After (railtracks 0.1.0) |
| --- | --- |
| `app/models/railtracks/registry.rb` | `Railtracks::Registry` in the gem |
| `app/models/railtracks/erasure_execution.rb` | `Railtracks::ErasureExecution` in the gem |
| `app/models/railtracks/receipt_store.rb` | `Railtracks::ReceiptStore` in the gem |
| `app/models/railtracks/recorded_erasure_execution.rb` | `Railtracks::RecordedErasureExecution` in the gem |
| `app/models/railtracks/due_for_erasure.rb` | `Railtracks::DueForErasure` in the gem |
| `app/models/railtracks/erasure_receipt.rb` | `Railtracks::ErasureReceipt < Railtracks::ApplicationRecord` |
| `erasure_receipts` table | `railtracks_erasure_receipts` table |
| `ErasureExecution.new(...).call(ref)` defaulted to `User` | target model comes from `target_model` or `model:` |

`AssociationErasureExecution` stays in the demo application because it encodes
the concrete `User has_many :notes` shape. A host that needs association erasure
should write the same small adapter around its own associations.

## Step 1: point the Gemfile at the gem

```ruby
# Gemfile
gem "railtracks"
```

For a checkout under development:

```ruby
gem "railtracks", path: "railtracks"
```

Run `bundle install`.

## Step 2: delete the duplicated application files

Remove the files listed above from `app/models/railtracks/`. Zeitwerk must not
see two definitions of the same constant. Keep only host-specific adapters, such
as the demo's `AssociationErasureExecution`.

## Step 3: configure the track

```ruby
# config/initializers/railtracks.rb
Rails.application.config.to_prepare do
  Railtracks.configure do |config|
    config.track :retention do |retention|
      retention.receipt_secret = ENV.fetch("RAILTRACKS_RECEIPT_SECRET")
      retention.registry = Railtracks::Registry.from_yaml(
        Rails.root.join("config/erasure.demo.yml")
      )
      retention.model_classes = [ User, Note ]
      retention.target_model = User
    end
  end
end
```

The old script built `ErasureExecution`, `ReceiptStore` and
`RecordedErasureExecution` by hand. It can now use the configured accessor:

```ruby
receipt = Railtracks.retention.recorded_execution.call(
  subject_ref,
  idempotency_key: "demo-#{SecureRandom.hex(8)}"
)
```

## Step 4: install the engine migration

```sh
bin/rails railtracks:install:migrations
bin/rails db:migrate
```

The migration version in this repository is `20261204000000`. It creates
`railtracks_erasure_receipts` with the check constraints, unique indexes and
append-only triggers for the current adapter.

### Existing demo data

If the old `erasure_receipts` table is empty, drop it or leave it unused and
install the new migration normally.

If it contains receipts you must keep, migrate the table before relying on the
new model. The exact SQL is adapter-specific; the shape is:

```sql
ALTER TABLE erasure_receipts RENAME TO railtracks_erasure_receipts;
```

Then recreate the index and trigger names the gem expects:

- `index_railtracks_erasure_receipts_on_plan_key`
- `index_railtracks_erasure_receipts_on_idempotency_key`
- `railtracks_erasure_receipts_row_append_only`
- `railtracks_erasure_receipts_delete_guard` (SQLite)
- `railtracks_erasure_receipts_truncate_guard` (PostgreSQL)

Do not edit the `actions`, `fingerprint` or `signature` values. Renaming the
table and objects keeps the canonical payload unchanged, so existing receipts
still verify with the same secret.

## Step 5: move the tests

The receipt tests still run through the dummy application, but they now assert
against the gem's classes and the prefixed table. In particular:

- raw SQL uses `railtracks_erasure_receipts`;
- trigger and index assertions use the prefixed names;
- `ErasureExecution` receives `model: "User"` or is built through
  `Railtracks.retention`;
- `RecordedErasureExecution` receives a model (or wraps an execution that has
  one).

Add a boundary test like `test/models/railtracks/gem_extraction_test.rb` so a
future move cannot silently reintroduce a second definition or a hardcoded demo
model in the gem.

## Step 6: verify

```sh
bin/rails db:test:prepare test
bin/rails runner script/core_loop.rb
```

The demo's `script/core_loop.rb` now uses `Railtracks.retention`, so it exercises
the same configuration path a host uses.
