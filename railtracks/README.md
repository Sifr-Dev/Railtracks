# Railtracks

Railtracks is an opt-in framework for Rails applications. It adds **tracks**:
small, removable guarantees Rails leaves to the application, implemented with
ActiveRecord, Railties, generators and instrumentation instead of replacing the
conventions that make Rails productive.

The framework is being extracted from the Railtracks demonstration application.
The first track is **retention**: declared personal-data actions, a frozen
erasure plan, transactional execution, append-only receipts, and a fail-closed
due-for-erasure query.

## Design rule

> A track may add a guarantee. It may not replace ActiveRecord, ActiveJob,
> routing, caching, or the Rails application structure.

Every track must be removable, must fail closed, and must expose its limits.

## Status

```
railtracks 0.1.0
  core engine and configuration
  retention track (in extraction)
```

The gem is not published yet. The demonstration application remains the test
host while the retention track is moved behind the engine.

## Installation

```ruby
# Gemfile
gem "railtracks"
```

```sh
bin/rails generate railtracks:install
bin/rails railtracks:install:migrations
bin/rails db:migrate
```

The install generator creates `config/initializers/railtracks.rb`. Nothing is
enabled until a track is configured.

## Tracks

| Track | Guarantee | Status |
|---|---|---|
| `retention` | Declared data actions, frozen plans, append-only erasure receipts, due reports | In extraction |
| `tenancy` | Fail-closed tenant boundaries | Planned |
| `audit` | Append-only evidence for changes | Planned |
| `outbox` | Transactional writes and idempotent jobs | Planned |
| `contracts` | Request and response contracts at the edge | Planned |

## Development

```sh
bundle install
bundle exec rake
```

The test host is the Rails application at the repository root. The gem lives in
`railtracks/`.

## Licence

MIT. See [LICENSE](LICENSE).
