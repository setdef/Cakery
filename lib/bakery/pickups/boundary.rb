# frozen_string_literal: true

module Bakery
  # The calendars of a device, and the events in them that are of pickups.
  #
  # A device's calendars answer these:
  #
  # - `look` gives its block how it stands: :allowed, :unasked, or :refused.
  # - `ask` asks somebody whether the app may, and then calls its block.
  # - `list` gives the calendars that can be written into, each a Calendar.
  # - `make` makes a calendar for the app, and returns its id, or nil.
  # - `events(from, to)` calls its block, on the main thread, with each KeptEvent from one time to
  #   another, however many years apart, in every calendar. It searches elsewhere, since that takes
  #   as long as it takes. A search that failed gives it nil.
  # - `add(calendar, choice, id, event)` puts a PickupEvent into a calendar, by its id, with an id
  #   of its own for the event.
  # - `change(kept, calendar, choice, id, event)` makes a KeptEvent say what a PickupEvent says, in
  #   that calendar, with that choice and that id, and keeps whatever else somebody put into it.
  #   Where it can't get there with all of that, it stays where it is.
  # - `remove(kept)` takes it away, and `delete_empty(calendar)` a calendar that has no event.
  # - `memory` and `memory=` have what this device remembers, a Hash of texts, Arrays, and Hashes.
  # - `soon` calls its block once whatever goes on now is over, and `when_changed` calls its block
  #   when the calendars or their events are others.
  module DeviceCalendars
    Calendar = Data.define(:id, :title, :account)
    # An event of an order's pickup. `key` is what this device calls it, which another device can
    # call otherwise. `id` is in the event, so every device reads it alike. `choice` is the id of the
    # choice that the app put it there for. Both are nil for one that somebody added. `added` is what
    # somebody wrote into it beside what the app writes.
    KeptEvent = Data.define(:key, :order, :choice, :calendar, :title, :starts, :ends, :id, :added)

    # Where the app can't have pickups in a calendar at all, such as one from a clone on a Mac.
    module None
      def self.look = nil
      def self.ask = nil
      def self.list = [] #: Array[Calendar]
      def self.make = nil
      def self.memory = {} #: Hash[String, untyped]
      def self.soon = nil
      def self.when_changed = nil
    end
  end
end
