# frozen_string_literal: true

require_relative "boundary"
require_relative "pickup_event"
require_relative "../common/telling"

module Bakery
  # Puts into the calendars of a device what the bakery says of the pickups: each that is still to
  # come is there once, in the calendar of the owner's last choice.
  #
  # The bakery doesn't have which calendar that is, since guests get what it has. It has an id of
  # the choice, which says nothing and is another with each choice, and the ids before it. Each
  # event carries the id of the choice that it was put there for, and each device remembers which
  # calendar it has for which id. A device whose calendar is of an earlier id goes by the events
  # that carry the new one, or else adds nothing. It moves the events of an earlier id, and leaves
  # alone those of an id that it has never heard of, which can be of a later choice than the one
  # that the bakery on this device knows of.
  class MirrorPickups
    # How long after a pickup its event is still looked at, so that one whose order moves to a later
    # day goes along, and how far ahead: in seconds. EventKit searches four years at the most.
    BEHIND = 30 * 24 * 60 * 60
    AHEAD = 4 * 365 * 24 * 60 * 60
    # No event of the app's starts before there was an app, and somebody who turns it off has all
    # of them taken away, however old.
    FIRST = Time.new(2026, 1, 1)

    # What of the bakery goes into the calendars. While it says the same, no change of the bakery has
    # anything to put there.
    def self.says(records)
      calendar = records.settings.calendar
      return [calendar.on] unless calendar.on

      orders = records.orders
      [calendar, orders.canceled.map(&:id), orders.unfinished.map { |order| orders.sample?(order.id) ? nil : Telling.pickup(order) }]
    end

    # `calendars` are those of the device, as DeviceCalendars says, and `words` presents an event: `event(found)` gives its title, of an
    # Output::ToFind. `orders` and `settings` are the repositories, and `clock` answers `now`.
    def initialize(calendars, words, orders:, settings:, clock:)
      @calendars = calendars
      @words = words
      @orders = orders
      @settings = settings
      @clock = clock
    end

    # The first and the last time of the events to look at, for `keep` or for `take_away`.
    def span(on) = [!on && memory["kept"] ? FIRST : @clock.now - BEHIND, @clock.now + AHEAD]

    # Puts them there, among the events of the calendars, and returns how that stands: :keeping, :elsewhere, when the calendar was
    # chosen on another device and nothing tells which it is, or :gone, when the one that was chosen
    # isn't there.
    def keep(events)
      into = found_calendar(events)
      by_order = events.group_by(&:order)
      by_order.each { |order, found| put_right(order, found, into) }
      add_missing(by_order, into) if into
      remember("kept" => true, "seen" => [*memory["seen"], choice].compact.uniq)
      return :keeping if into

      remembered.key?(choice) ? :gone : :elsewhere
    end

    # Takes away every event that the app keeps, also those of pickups that have passed. What
    # somebody added stays theirs. Where this device has kept none since it last did this, only
    # those that another can have put there since are looked for.
    def take_away(events)
      events.each { |one| @calendars.remove(one) if one.choice }
      calendar = @settings.calendar
      id = remembered[calendar.id] if calendar.made
      @calendars.delete_empty(id) if id
      remember("kept" => false)
    end

    private

    # The id of the calendar of the choice that holds, as this device remembers it, or as the
    # events of that choice have it.
    def found_calendar(events)
      listed = @calendars.list.map(&:id)
      id = remembered[choice]
      return id if listed.include?(id)

      id = events.select { |one| one.choice == choice }.map(&:calendar).tally.max_by { |calendar, count| [count, calendar] }&.first
      return unless id && listed.include?(id)

      remember("calendars" => { **remembered, choice => id })
      id
    end

    # The events of one order. There is one of them once its pickup is to come, and none once it was
    # canceled.
    def put_right(id, found, into)
      # An order that this device has never heard of is one that it is behind on.
      return unless @orders.heard_of?(id)

      # One that somebody added is theirs until there is a calendar for it to join the others in.
      ours = found.select { |one| known?(one.choice) && (one.choice || into) }
      order = @orders.find(id)
      return ours.each { |one| @calendars.remove(one) } if !order || order.canceled
      # One of an id that nobody here has heard of can be the one that stays.
      return unless order.pickup > @clock.now && found.all? { |one| known?(one.choice) }

      keep_one(ours, order, into)
    end

    def known?(id) = id.nil? || id == choice || memory["seen"].to_a.include?(id) || @settings.calendar.replaced.include?(id)

    # Which of two stays has to come out the same on every device, or each takes away the one that
    # another keeps. So it goes by what is in the events, and never by what a device calls them.
    def keep_one(found, order, into)
      stays, *doubles = found.sort_by { |one| rank(one) }
      return unless stays

      event = event(order)
      # Two that somebody added, and that nothing tells apart, get ids first. One goes at a later
      # look, when every device reads which.
      return found.each { |one| bring_up_to_date(one, event, into) } if !stays.id && doubles.any? { |one| rank(one) == rank(stays) }

      doubles.each { |one| @calendars.remove(one) }
      bring_up_to_date(stays, event, into)
    end

    # One that somebody added comes before one that the app made, which has nothing of theirs, and
    # then one of the choice that holds.
    def rank(one) = [by_hand?(one) ? 0 : 1, one.choice == choice ? 0 : 1, one.id.to_s, one.added]

    # The id of one that somebody added begins with a 0 once the app keeps it, and of one that the
    # app made with a 1.
    def by_hand?(one) = !one.id || one.id.start_with?("0")

    # One of an earlier choice goes where the pickups are now.
    def bring_up_to_date(kept, event, into)
      same = kept.title == event.title && kept.starts.to_i == event.starts.to_i && kept.ends.to_i == event.ends.to_i
      return @calendars.change(kept, into, choice, kept.id || "0#{@settings.next_id}", event) if into && kept.choice != choice

      @calendars.change(kept, kept.calendar, kept.choice, kept.id, event) unless same
    end

    def add_missing(found, into)
      id = choice or return
      @orders.unfinished.each do |order|
        @calendars.add(into, id, "1#{@settings.next_id}", event(order)) if order.pickup > @clock.now && !found.key?(order.id) && !@orders.sample?(order.id)
      end
    end

    def event(order) = Telling.pickup(order).then { |pickup| PickupEvent.new(order: pickup.order, title: @words.event(pickup.found), starts: pickup.starts, ends: pickup.ends) }
    def choice = @settings.calendar.id
    def memory = @calendars.memory
    def remembered = memory["calendars"] || {} #: Hash[String, String]

    def remember(more)
      @calendars.memory = { **memory, **more }
    end
  end
end
