class ApplicationController < ActionController::Base
  # Explicit because Brakeman cannot infer the framework default through the
  # conditional `allow_browser` guard below.
  protect_from_forgery with: :exception

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
end
