# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.cache_store = :null_store
  config.active_support.deprecation = :log
end
