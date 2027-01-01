# frozen_string_literal: true

require_relative "../../bakery/opening/output"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Settings, how the bakery works, for its staff to change.
    class SettingsPresenter
      # What stands before each number, and what it counts.
      CAPTIONS = {
        tiers_a_day: ["Time in a day for", "tiers"], oven_room: ["The oven holds", "cakes"], bake: ["Begin to bake", "hours before the pickup"], decorate: ["Begin to decorate", "hours before the pickup"],
        first_tier: ["First tier", "dollars"], more_each_tier: ["More for each tier below", "dollars"], another_flavor: ["Another flavor", "dollars"], piping: ["Each level of piping, for a tier", "dollars"], rush: ["Rush", "percent of the work"]
      }.freeze

      # The address has the version of the app. Cutter writes it for each release, as .config/cutter.yml says.
      PRIVACY = ViewModels::Privacy.new(text: "setdef doesn’t collect any information through Cakery.", title: "Privacy Policy", address: "https://github.com/setdef/Cakery/blob/v0.1.0/PRIVACY.md")

      def initialize(shown)
        @shown = shown
        shown.privacy = PRIVACY
        shown.about_prices = "An order keeps the prices of the day that it was taken."
      end

      # An Output::Settings.
      def settings(settings)
        @shown.name = settings.name
        @shown.sample = settings.sample
        @shown.work = settings.work.map { |one| number(one) }
        @shown.prices = settings.prices.map { |one| number(one) }
        @shown.rush = number(settings.rush)
      end

      private

      # An Output::Setting.
      def number(setting)
        caption, unit = CAPTIONS.fetch(setting.name)
        value = setting.money ? setting.number / 100.0 : setting.number
        cents = setting.money ? 100 : 1
        ViewModels::Setting.new(name: setting.name, caption:, unit:, value:, words: "#{value} #{unit}", lowest: setting.lowest / cents, highest: setting.highest / cents, step: setting.name == :rush ? 5 : 1)
      end
    end
  end
end
