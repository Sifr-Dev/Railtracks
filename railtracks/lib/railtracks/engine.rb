# frozen_string_literal: true

module Railtracks
  # The engine exists so the gem can ship models, migrations, generators and
  # initializers the Rails way. It does not replace the host application's
  # engine, routes, or asset pipeline.
  class Engine < ::Rails::Engine
    isolate_namespace Railtracks

    # Engine migrations live in db/migrate and are copied into the host with
    # `bin/rails railtracks:install:migrations`. They are not run automatically
    # so the host controls when the append-only table is created.
    config.generators do |g|
      g.test_framework :minitest, fixture: false
    end
  end
end
