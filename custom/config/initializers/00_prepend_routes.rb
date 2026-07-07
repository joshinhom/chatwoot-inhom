# frozen_string_literal: true

# Prepends custom routes ahead of core's, so custom/ controllers take over shared
# paths (e.g. /captain/*) that core defines unconditionally. Prepend is required:
# appended routes lose first-match-wins to core's earlier definitions.
#
# This file is required during application.rb's class body (before autoloading is set
# up), so it must define the Custom namespace inline via nested style rather than the
# compact `Custom::RoutesRailtie` form, which would reference an as-yet-undefined Custom.
module Custom
  class RoutesRailtie < ::Rails::Railtie # rubocop:disable Style/ClassAndModuleChildren
    initializer 'custom.prepend_routes', after: :add_routing_paths do |_app|
      custom_routes = Rails.root.join('custom/config/routes.rb')
      Rails.application.routes.prepend { instance_eval(File.read(custom_routes), custom_routes.to_s) } if custom_routes.exist?
    end
  end
end
