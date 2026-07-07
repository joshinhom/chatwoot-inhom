# frozen_string_literal: true

# Loaded via `instance_eval` from within a `Rails.application.routes.prepend { ... }`
# block set up by custom/config/initializers/00_prepend_routes.rb. Prepending makes
# these routes win first-match against core's unconditional `namespace :captain` block
# (whose controllers live in enterprise/). This file must contain mapper DSL calls
# directly and must NOT wrap itself in `Rails.application.routes.draw` or `prepend` —
# it already runs inside the prepend mapper context.

scope 'api/v1/accounts/:account_id', module: 'custom/api/v1/accounts', defaults: { format: 'json' } do
  namespace :captain do
    resources :assistants, only: [:index, :show, :create, :update, :destroy] do
      member { post :playground }
      resources :inboxes, only: [:index, :create, :destroy]
    end
    resources :documents, only: [:index, :show, :create, :destroy] do
      member { post :sync }
    end
    resources :assistant_responses, only: [:index, :show, :update, :destroy]
  end
end
