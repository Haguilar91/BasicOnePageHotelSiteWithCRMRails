require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
# require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
# require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
# require "action_cable/engine"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module HotelMeson
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])


    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Don't generate system test files.
    config.generators.system_tests = nil

    # Bilingual site support (see config/locales/es.yml, en.yml).
    config.i18n.available_locales = [ :es, :en ]
    config.i18n.default_locale = :es

    # Serve uploads through Rails at a permanent URL instead of redirecting
    # to a signed one that expires in minutes. The redirect answers
    # "private, max-age=300", so Cloudflare never cached a single photo and
    # every view hit the Pi; the proxy answers "public, immutable" for a
    # year, so each image is fetched from the Pi about once. It also gives
    # og:image a URL that still works when a chat app fetches it days later.
    config.active_storage.resolve_model_to_route = :rails_storage_proxy
  end
end
