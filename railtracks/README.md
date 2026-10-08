# Railtracks

Railtracks is an opt-in framework for Rails applications. It adds **tracks**:
small, removable guarantees Rails leaves to the application, implemented with
ActiveRecord, Railties, generators and instrumentation instead of replacing the
conventions that make Rails productive.

The first track is **retention**: declared personal-data actions, a frozen
erasure plan, transactional execution, append-only HMAC receipts, and a
fail-closed due-for-erasure query.

## Design rule

> A track may add a guarantee. It may not replace ActiveRecord, ActiveJob,
> routing, caching, or the Rails application structure.

Every track must be removable, must fail closed, and must expose its limits.

## Status

```
railtracks 0.1.0
  core engine and configuration
  retention track
```

The gem is ready for a 0.1.0 release candidate. The repository's root Rails
application is the dummy/test host; it exercises the engine through a path
dependency.

## Requirements

| Component | Supported |
| --- | --- |
| Ruby | 3.2, 3.3, 3.4 |
| Rails | 7.2, 8.0, 8.1 |
| Databases | SQLite (development/test), PostgreSQL (production evidence store) |

## Installation

```ruby
# Gemfile
gem "railtracks"
```

```sh
bundle install
bin/rails generate railtracks:install
bin/rails railtracks:install:migrations
bin/rails db:migrate
```

The install generator writes `config/initializers/railtracks.rb`. The migration
copies the engine migration into the host. Nothing is enabled until the
retention track is configured.

**Keep a SQL structure dump.** The append-only triggers and check constraints
cannot be represented in `schema.rb`:

```ruby
# config/application.rb
config.active_record.schema_format = :sql
```

See [docs/install.md](docs/install.md) for the full guide.

## Configuration

```ruby
# config/initializers/railtracks.rb
Rails.application.config.to_prepare do
  Railtracks.configure do |config|
    config.track :retention do |retention|
      retention.receipt_secret = Rails.application.credentials.railtracks_secret
      retention.registry = Railtracks::Registry.from_yaml(
        Rails.root.join("config/railtracks.yml")
      )
      retention.model_classes = [ User, Note ]
      retention.target_model = User
    end
  end
end
```

`Railtracks.configure` validates the registry, the receipt secret and the model
classes during boot. An invalid configuration fails at boot rather than at the
first erasure request.

## Usage

```ruby
receipt = Railtracks.retention.recorded_execution.call(
  "subject-123",
  idempotency_key: "request-2025-02-18-0001"
)

receipt.verified?(Railtracks.retention.receipt_secret) # => true
```

Planning, auditing and due reports are separate, non-writing services:

```ruby
registry = Railtracks.retention.registry
registry.plan(subject: "subject-123", as_of: Time.now.utc)

Railtracks::SchemaAudit.new(registry, [ User, Note ]).findings
Railtracks.retention.due_for_erasure.call(limit: 100)
```

There is no default model. Supply `target_model` in configuration or pass
`model:` explicitly:

```ruby
Railtracks.retention.execution(model: "Account").call("subject-123")
```

## Tracks

| Track | Guarantee | Status |
| --- | --- | --- |
| `retention` | Declared data actions, frozen plans, append-only erasure receipts, due reports | 0.1.0 |
| `tenancy` | Fail-closed tenant boundaries | Planned |
| `audit` | Append-only evidence for changes | Planned |
| `outbox` | Transactional writes and idempotent jobs | Planned |
| `contracts` | Request and response contracts at the edge | Planned |

## Documentation

- [Install](docs/install.md)
- [Configuration](docs/configuration.md)
- [Security model](docs/security-model.md)
- [Limits](docs/limits.md)
- [Upgrade](docs/upgrade.md)
- [Migrating from the demo application](docs/migration-from-demo.md)

## Development

```sh
bundle install
bundle exec rake test
bundle exec rubocop
```

The dummy application is the Rails app at the repository root. The gem lives in
`railtracks/`.

CI runs the test suite on Rails 7.2, 8.0 and 8.1 with Ruby 3.2, 3.3 and 3.4 on
SQLite, plus a PostgreSQL leg for Rails 8.1 and Ruby 3.4.

## Licence

MIT. See [LICENSE](LICENSE).
