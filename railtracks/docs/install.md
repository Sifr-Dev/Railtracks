# Install

## Requirements

- Ruby 3.2, 3.3 or 3.4.
- Rails 7.2, 8.0 or 8.1.
- SQLite for development and tests, or PostgreSQL for a durable evidence store.
  The engine migration detects the adapter and installs the matching check
  constraints and append-only triggers.

## Add the gem

```ruby
# Gemfile
gem "railtracks"
```

```sh
bundle install
```

## Generate the initializer and migration

```sh
bin/rails generate railtracks:install
bin/rails railtracks:install:migrations
```

The install generator writes `config/initializers/railtracks.rb`. The migration
copy step is what creates `railtracks_erasure_receipts` in the host.

## Keep SQL structure dumps

The append-only boundary lives in database objects that `schema.rb` cannot
express: check constraints, partial uniqueness rules and triggers. Use:

```ruby
# config/application.rb
config.active_record.schema_format = :sql
```

Load the correct dump for the adapter. A host running both adapters in different
environments should select the dump explicitly:

```ruby
# development and test on SQLite; production on PostgreSQL
unless Rails.env.production?
  ENV["SCHEMA"] ||= "db/sqlite_structure.sql" if ENV.fetch("RAILTRACKS_DB_ADAPTER", "sqlite3") == "sqlite3"
end
```

A `schema.rb` build silently loses the triggers. The model tests and the
database-boundary tests in this repository fail when the triggers are missing,
so keep them in CI.

## Run the migration

```sh
bin/rails db:migrate
```

The migration is adapter-aware:

- **SQLite**: `json` column, `GLOB`/`length` check constraints, update and
  delete triggers.
- **PostgreSQL**: `jsonb` column, regular-expression check constraints, a
  row-level `UPDATE`/`DELETE` trigger, and a statement-level `TRUNCATE` guard.

Verify the table exists and is protected:

```sh
bin/rails runner 'puts Railtracks::ErasureReceipt.table_name'
# railtracks_erasure_receipts
```

## Configure a track

Nothing is active until the track is enabled. See
[configuration](configuration.md).

## Troubleshooting

- **`Migrations are pending` after adding the gem**: run
  `bin/rails railtracks:install:migrations` and `bin/rails db:migrate`.
- **Triggers missing after a schema load**: the host loaded `schema.rb` instead
  of a SQL dump. Set `config.active_record.schema_format = :sql` and point
  `SCHEMA` at the right dump.
- **`The retention track requires ...` at boot**: `Railtracks.configure`
  validates the registry, secret, model classes and target model. Fix the
  initializer rather than disabling validation.
