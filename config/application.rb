# frozen_string_literal: true

require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)
require 'view_component/version'

module SearchWorks
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # load all marc fields
    config.autoload_paths << "#{root}/app/models/marc_fields"

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks chat_evaluation])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    config.time_zone = 'Pacific Time (US & Canada)'

    # config.eager_load_paths << Rails.root.join("extras")

    config.middleware.insert 0, Rack::UTF8Sanitizer
    config.search_logger = ActiveSupport::Logger.new(Rails.root + 'log/search.log')

    config.view_component.previews.controller = "ViewComponentPreviewController"
    config.lookbook.preview_controller = "ViewComponentPreviewController"
    config.active_storage.variant_processor = :disabled
  end
end
