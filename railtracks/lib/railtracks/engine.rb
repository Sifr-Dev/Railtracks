# frozen_string_literal: true

module Railtracks
  # The engine exists so the gem can ship models, migrations, generators and
  # initializers the Rails way. It does not replace the host application's
  # engine, routes, or asset pipeline.
  class Engine < ::Rails::Engine
    isolate_namespace Railtracks
  end
end
