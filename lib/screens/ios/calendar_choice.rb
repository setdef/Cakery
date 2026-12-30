# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

Step.framework("EventKit")
Step.framework("EventKitUI")

module Bakery
  module IOS
    # Somebody chooses the calendar for all pickups, in the system's chooser, or has the app make
    # one.
    class CalendarChoice < C::NSObject
      adopt :EKCalendarChooserDelegate

      # The system's chooser among the calendars that can be written into, with one chosen.
      def self.chooser(chosen)
        store = C::EKEventStore.new
        chooser = C::EKCalendarChooser.alloc.init_with_selection_style(
          C::EKCalendarChooserSelectionStyleSingle, display_style: C::EKCalendarChooserDisplayWritableCalendarsOnly,
                                                    entity_type: C::EKEntityTypeEvent, event_store: store
        )
        one = chosen && store.calendar_with_identifier(chosen)
        chooser.selected_calendars = C::NSSet.set_with_array([one]) if one
        chooser.shows_done_button = true
        chooser.shows_cancel_button = true
        chooser
      end

      # `screen` is what the chooser goes over, and `calendar` what House#pickup_calendar gives. `chooser` makes it,
      # with the id of the calendar that is chosen, or nil.
      def initialize(screen, calendar, chooser: CalendarChoice.method(:chooser))
        super()
        @screen = screen
        @controller, @calendar = calendar
        @chooser = chooser
      end

      def show
        @controller.look
        chooser = @chooser.call(@calendar.chosen)
        chooser.delegate = self if chooser.responds_to_selector("setDelegate:")
        chooser.title = @calendar.of_calendar
        chooser.toolbar_items = [C::UIBarButtonItem.alloc.init_with_title(@calendar.of_new, style: C::UIBarButtonItemStylePlain, target: self, action: :make)]
        @pages = C::UINavigationController.alloc.init_with_root_view_controller(chooser)
        @pages.toolbar_hidden = false
        @screen.present_view_controller(@pages, animated: true, completion: nil)
      end

      def calendar_chooser_did_finish(chooser)
        chosen = chooser.selected_calendars.any_object
        @controller.choose(chosen.calendar_identifier.to_s) if chosen
        leave
      end

      def calendar_chooser_did_cancel(_chooser) = leave

      def make(_sender)
        @controller.make
        leave
      end

      private

      def leave = @pages.dismiss_view_controller_animated(true, completion: nil)
    end
  end
end
