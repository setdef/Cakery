# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

Step.framework("EventKit")
Step.framework("EventKitUI")

module Bakery
  module IOS
    # Puts the event of a pickup before somebody, in the system's own screen, where they change
    # what they like and add it to a calendar of theirs. That screen needs no leave: the app sees
    # no calendar and no event.
    class PickupEditing < C::NSObject
      adopt :EKEventEditViewDelegate

      # The system's screen with the event of a CalendarEntry.
      def self.editor(entry)
        store = C::EKEventStore.new
        editor = C::EKEventEditViewController.new
        editor.event_store = store
        editor.event = event(entry, store)
        editor
      end

      def self.event(entry, store)
        event = C::EKEvent.event_with_event_store(store)
        event.title = entry.title
        event.start_date = C::NSDate.date_with_time_interval_since1970(entry.starts.to_f)
        event.end_date = C::NSDate.date_with_time_interval_since1970(entry.ends.to_f)
        # With no zone, it stays at that time on the clock wherever somebody looks.
        event.time_zone = nil
        event.url = C::NSURL.url_with_string(entry.url)
        event
      end

      # `screen` is what the editor goes over. `editor` makes it, of a CalendarEntry.
      def initialize(screen, editor: PickupEditing.method(:editor))
        super()
        @screen = screen
        @editor = editor
      end

      def show(entry)
        editor = @editor.call(entry)
        editor.edit_view_delegate = self if editor.responds_to_selector("setEditViewDelegate:")
        @screen.present_view_controller(editor, animated: true, completion: nil)
      end

      def event_edit_view_controller(editor, did_complete_with_action: nil) = editor.dismiss_view_controller_animated(true, completion: nil)
    end
  end
end
