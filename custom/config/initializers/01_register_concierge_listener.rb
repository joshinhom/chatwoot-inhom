# frozen_string_literal: true

# Registers Custom::ConciergeListener with AsyncDispatcher.
#
# Core's `prepend_mod_with('AsyncDispatcher')` (config/initializers/01_inject_enterprise_edition_module.rb)
# only looks up modules under namespaces listed in `ChatwootApp.extensions` (i.e. `Enterprise::*`),
# so it will never discover a `Custom::*` module. We therefore prepend our own module onto
# `AsyncDispatcher` directly, mirroring the shape of `Enterprise::AsyncDispatcher`
# (enterprise/app/dispatchers/enterprise/async_dispatcher.rb) but wired independently.
#
# This file is `require`d directly from `application.rb`'s class body (see
# `config/application.rb`'s `custom_initializers` block), long before autoloading/eager
# loading is available. We defer everything into `config.to_prepare`, which Rails runs once
# initialization completes (and again on every reload in development) so `AsyncDispatcher`
# and `Custom::ConciergeListener` are safely resolvable by then. Registering this `to_prepare`
# callback here also guarantees it runs BEFORE `config/initializers/event_handlers.rb`'s own
# `to_prepare` block (which calls `Dispatcher.instance.load_listeners`, i.e. reads
# `AsyncDispatcher#listeners`) — Rails runs `to_prepare` callbacks in registration order, and
# this file is `require`d earlier in boot than core's `config/initializers/*.rb` files.
Rails.application.config.to_prepare do
  module Custom::AsyncDispatcher
    def listeners
      super + [Custom::ConciergeListener.instance]
    end
  end

  AsyncDispatcher.prepend(Custom::AsyncDispatcher) unless AsyncDispatcher.ancestors.include?(Custom::AsyncDispatcher)
end
