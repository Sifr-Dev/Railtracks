# frozen_string_literal: true

source "https://rubygems.org"

# The root Gemfile is the dummy host. The published gem stays minimal; these
# are the only runtime pieces the host needs to prove the framework's claims.
gem "railties", "~> 8.1.3.1"
gem "activerecord", "~> 8.1.3.1"
gem "railtracks", path: "railtracks"

eval_gemfile "gemfiles/common.gemfile"

# date-pinned versions (as-of resolution)
gem "io-console", "0.9.4"
gem "parser", "3.3.12.0"
