# frozen_string_literal: true

# Root namespace for all inHom-specific extension code loaded from `custom/`.
#
# Defining this constant is required (not cosmetic): the enterprise-edition
# module injector (config/initializers/01_inject_enterprise_edition_module.rb)
# iterates over every entry in `ChatwootApp.extensions` and, for each, resolves
# a root namespace constant via `const_get_maybe_false`. If the `Custom`
# constant is undefined that helper returns `false`, and the subsequent
# `false&.const_defined?` call raises (safe-navigation only guards `nil`),
# crashing app boot. Mirrors `enterprise/lib/enterprise.rb`.
module Custom
end
