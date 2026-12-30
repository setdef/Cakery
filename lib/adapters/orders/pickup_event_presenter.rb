# frozen_string_literal: true

require_relative "../../bakery/pickups/output"
require_relative "../common/elsewhere_presenter"
require_relative "../formats/calendar_file"
require_relative "../formats/calendar_mark"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::PickupEvent, what a calendar gets for the pickup of an order.
    class PickupEventPresenter
      # `links` is the CalendarMark for the events of pickups.
      def initialize(shown, links = CalendarMark.new)
        @shown = shown
        @links = links
      end

      # An Output::Pickup, or nil.
      def pickup_event(event, sample:)
        @shown.entry = event && entry(event)
        @shown.hindrance = ("Sample orders stay in the app." if sample)
      end

      private

      def entry(event)
        title = ElsewherePresenter.new.event(event.found)
        url = @links.added(event.order)
        # The same uid for the same order, so that a calendar app can tell that it has it.
        file = CalendarFile.of(title:, starts: event.starts, ends: event.ends, url:, uid: url)
        ViewModels::CalendarEntry.new(event.order, title, event.starts, event.ends, url, file)
      end
    end
  end
end
