# frozen_string_literal: true

# Loaded via `instance_eval` from within the main `Rails.application.routes.draw` block
# in config/routes.rb, so this file must contain mapper DSL calls directly and must NOT
# wrap itself in another `Rails.application.routes.draw do ... end` — doing so would
# invoke `draw` reentrantly and clear all routes defined so far.
#
# Subsequent tasks will add captain-compatible routes here.
