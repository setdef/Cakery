# frozen_string_literal: true

require_relative "../../bakery/staff/output"
require_relative "../common/elsewhere_presenter"
require_relative "../common/view_models"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Reminders, what somebody hears of on this device, for them to choose.
    class RemindersPresenter
      def initialize(shown)
        @shown = shown
        shown.of_cakes = "When a cake is done"
        shown.of_pickups = "Before a pickup"
      end

      # An Output::Reminders.
      def reminders(now)
        @shown.about = about(now)
        @shown.cakes = now.cakes
        @shown.pickups = now.pickups
        @shown.possible = now.possible
        @shown.refused = now.refused
        @shown.why_not = why_not(now)
        @shown.ahead = ViewModels::Ahead.new("Tell me", "hours before the pickup", now.minutes / 60.0)
      end

      # Each an Output::Due.
      def due(due)
        @shown.due = due.map { |one| ViewModels::Due.new(one.id, one.order, one.title, "#{one.customer}: #{one.text}", ElsewherePresenter.new.answers(one.answers), "More Minutes") }
      end

      def not_here(several)
        @shown.not_here = ViewModels::Notice.new("That Order Isn’t Here", "It isn’t in the bakery that is open.#{' Go to another of your bakeries, and choose the link again.' if several}")
      end

      private

      def about(now)
        ["This device tells you, also while Cakery is closed. A notification says which cake it is by its size, its flavors, and the number of its order.",
         *("While Cakery is closed, it can’t always hear of what another device changed, and can then tell you of a time that is no longer so." if now.shared),
         *("The sample orders make no notifications." if now.sample)].join(" ")
      end

      def why_not(now)
        return "This copy of Cakery can’t send notifications. Ask whoever set it up for one that can. The oven in Cakery shows how many minutes a cake still needs." unless now.possible

        "Notifications of Cakery are off in the settings of this device. Allow them there, under Notifications, and you hear of what you chose here." if now.refused
      end
    end
  end
end
