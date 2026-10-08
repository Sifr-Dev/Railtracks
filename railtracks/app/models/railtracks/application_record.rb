# frozen_string_literal: true

module Railtracks
  # Abstract base class for every model the engine owns.
  #
  # It deliberately does not inherit from the host application's
  # ApplicationRecord: the host may define its own conventions, callbacks or
  # table-name prefix, and gem-owned tables must not inherit them. The engine
  # models set their prefixed table names explicitly so the host's
  # `table_name_prefix` cannot move evidence to another table.
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end
