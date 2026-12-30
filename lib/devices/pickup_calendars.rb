# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "json"
require "step"
require_relative "../bakery/pickups/boundary"
require_relative "log"

Step.framework("EventKit")

module Bakery
  # The calendars of a Mac, an iPhone, or an iPad, by EventKit, as DeviceCalendars says.
  #
  # The system ends an app that asks to see them without saying why it would, so whoever makes one of
  # these has to look for that first.
  class PickupCalendars
    MEMORY = "PickupCalendars"
    # What the app's calendar is called.
    TITLE = "Bakery Pickups"
    # In seconds, within the four years that EventKit searches at once.
    SPAN = 3 * 365 * 24 * 60 * 60
    # Where somebody's events can begin and end, for a calendar to have none.
    EVER = [Time.utc(1970), Time.utc(2100)].freeze

    # `trial` gives the names on this device, and `links` is the CalendarMark of the events.
    # `store` is an EKEventStore, and `settings` the user defaults of this device. `status` gives how
    # it stands for events, `new_event` an event of a store, and `new_calendar` a calendar for events.
    # `elsewhere` runs its block on another thread, and `back` on the main one.
    def initialize(store = Step::EKEventStore.new, settings = Step::NSUserDefaults.standard_user_defaults, trial:, links:,
                   elsewhere: ->(&work) { Thread.new(&work) }, back: ->(&work) { Step.on_main_async(&work) },
                   status: -> { Step::EKEventStore.authorization_status_for_entity_type(Step::EKEntityTypeEvent) },
                   new_event: ->(on) { Step::EKEvent.event_with_event_store(on) },
                   new_calendar: ->(on) { Step::EKCalendar.calendar_for_entity_type(Step::EKEntityTypeEvent, event_store: on) })
      @memory = trial.name(MEMORY)
      @title = trial.name(TITLE)
      @links = links
      @store = store
      @settings = settings
      @status = status
      @new_event = new_event
      @new_calendar = new_calendar
      @elsewhere = elsewhere
      @back = back
      @log = Log.new("calendars")
      # The events of the last look, by their keys.
      @found = {}
    end

    # Write-only access counts as none, since it can't read even what the app wrote.
    def look
      yield({ Step::EKAuthorizationStatusNotDetermined => :unasked, Step::EKAuthorizationStatusFullAccess => :allowed }.fetch(@status.call, :refused))
    end

    def ask(&done)
      @store.request_full_access_to_events_with_completion do |_granted, error|
        failed("ask", error.localized_description) if error
        Step.on_main_async do
          # A store that was made before the leave doesn't see the calendars until then.
          @store.reset
          done.call
        end
      end
    end

    def list
      @store.calendars_for_entity_type(Step::EKEntityTypeEvent).to_a.select(&:allows_content_modifications?).map do |calendar|
        DeviceCalendars::Calendar.new(calendar.calendar_identifier.to_s, calendar.title.to_s, calendar.source.title.to_s)
      end
    end

    # One that the app made before, on this device or another, serves again.
    def make
      there = list.find { |calendar| calendar.title == @title }
      return there.id if there

      calendar = @new_calendar.call(@store)
      calendar.title = @title
      calendar.source = source or return
      @store.save_calendar(calendar, commit: true)
      calendar.calendar_identifier.to_s
    rescue Step::Error => e
      failed("make a calendar", e.message)
    end

    # EventKit can't say whether a calendar has no event at all, so this searches every year that
    # one of somebody's can be in, elsewhere, since that takes a while.
    def delete_empty(id)
      calendar = @store.calendar_with_identifier(id) or return
      @elsewhere.call do
        empty = spans(*EVER).all? { |from, to| search(from, to, [calendar]).empty? }
        @back.call { remove_calendar(calendar) } if empty
      rescue StandardError => e
        failed("search", e.message)
      end
    end

    # Apple's page on eventsMatchingPredicate: says that it is synchronous, and to run it on another
    # thread than the main one for an app that shouldn't wait.
    def events(from, to, &done)
      @elsewhere.call do
        found = {} #: Hash[String, untyped]
        # A search that fails gives nil, so that nobody takes it for calendars with no events.
        kept = nil
        begin
          kept = spans(from, to).flat_map { |start, stop| search(start, stop, nil) }.filter_map { |event| kept_of(event, found) }.uniq(&:key)
        rescue StandardError => e
          failed("search", e.message)
        ensure
          @back.call do
            @found = found
            done.call(kept)
          end
        end
      end
    end

    def add(calendar, choice, id, event)
      one = @new_event.call(@store)
      one.calendar = @store.calendar_with_identifier(calendar) or return
      write(one, choice, id, event)
    end

    # What somebody added to the event stays, since only these parts of it are written.
    def change(kept, calendar, choice, id, event)
      one = @found[kept.key] or return
      target = calendar != kept.calendar && @store.calendar_with_identifier(calendar)
      return write(one, choice, id, event) unless target

      from = one.calendar
      mark = one.url
      one.calendar = target
      return if write(one, choice, id, event)

      # What wasn't saved mustn't go along with whatever is saved next.
      one.calendar = from
      one.url = mark
      return if make_anew(one, target, choice, id, event)

      # It stays, with the choice that it had, at the time that is so.
      write(one, kept.choice, id, event) unless kept.choice.nil? || says?(kept, event)
    end

    def remove(kept)
      one = @found.delete(kept.key) or return
      @store.remove_event(one, span: Step::EKSpanThisEvent)
    rescue Step::Error => e
      failed("remove an event", e.message)
    end

    def memory
      kept = @settings.string_for_key(@memory)
      kept ? JSON.parse(kept.to_s) : {}
    end

    def memory=(memory)
      @settings.set_object(JSON.generate(memory), for_key: @memory)
    end

    def soon(&) = Step.on_main_async(&)

    def when_changed(&block)
      @watching = Step::NSNotificationCenter.default_center.add_observer_for_name(Step::EKEventStoreChangedNotification, object: @store, queue: Step::NSOperationQueue.main_queue) { |_notification| block.call }
    end

    private

    def remove_calendar(calendar)
      @store.remove_calendar(calendar, commit: true)
    rescue Step::Error => e
      failed("delete a calendar", e.message)
    end

    def spans(from, to) = from.to_i.step(to.to_i - 1, SPAN).map { |start| [Time.at(start), Time.at([start + SPAN, to.to_i].min)] }

    def search(from, to, calendars)
      predicate = @store.predicate_for_events_with_start_date(date(from), end_date: date(to), calendars:)
      @store.events_matching_predicate(predicate).to_a
    end

    # The KeptEvent of an event that is of a pickup, or nil for any other, which the app leaves alone.
    def kept_of(event, found)
      url = event.url
      order, choice, id = @links.read(url ? url.absolute_string.to_s : "")
      return unless order

      key = event.calendar_item_identifier.to_s
      found[key] ||= event
      added = [event.notes.to_s, event.location.to_s, event.alarms.to_a.size].inspect
      DeviceCalendars::KeptEvent.new(key, order, choice, event.calendar.calendar_identifier.to_s, event.title.to_s, time(event.start_date), time(event.end_date), id, added)
    end

    # Returns whether the store took it.
    def write(one, choice, id, event)
      one.title = event.title
      one.start_date = date(event.starts)
      one.end_date = date(event.ends)
      # With no zone, it stays at that time on the clock wherever somebody looks.
      one.time_zone = nil
      # One that stays as somebody added it keeps its mark.
      one.url = Step::NSURL.url_with_string(choice ? @links.kept(event.order, choice, id) : @links.added(event.order))
      @store.save_event(one, span: Step::EKSpanThisEvent)
      true
    rescue Step::Error => e
      failed("save an event", e.message)
      false
    end

    def says?(kept, event) = kept.title == event.title && kept.starts.to_i == event.starts.to_i && kept.ends.to_i == event.ends.to_i

    # Apple says nowhere that an event can go to a calendar of another account, so where the store
    # refuses that, this makes it anew there, with what somebody added, and takes the other away only
    # once that is saved. Whoever was invited to it, and how it repeats, can't be had, so such an event
    # stays where it is. Returns whether it is in the other calendar now.
    def make_anew(one, target, choice, id, event)
      return false if one.has_attendees? || one.has_recurrence_rules?

      # A calendar that takes no places on a map takes their names.
      [one.structured_location, nil].uniq.each do |place|
        copy = copy_of(one, place)
        copy.calendar = target
        return discard(one) if write(copy, choice, id, event)
      end
      false
    end

    def copy_of(one, place)
      @new_event.call(@store).tap do |copy|
        copy.notes = one.notes
        copy.location = one.location
        copy.structured_location = place if place
        copy.availability = one.availability unless one.availability == Step::EKEventAvailabilityNotSupported
        one.alarms.to_a.each { |alarm| copy.add_alarm(alarm.copy) }
      end
    end

    # Where the other stays all the same, a later look finds two, and keeps the one of the choice.
    def discard(one)
      @store.remove_event(one, span: Step::EKSpanThisEvent)
      true
    rescue Step::Error => e
      failed("remove an event", e.message)
      true
    end

    # Where a calendar that the app makes goes: where the owner's new events go.
    def source
      default = @store.default_calendar_for_new_events
      default ? default.source : @store.sources.to_a.find { |one| one.source_type == Step::EKSourceTypeLocal }
    end

    def date(time) = Step::NSDate.date_with_time_interval_since1970(time.to_f)
    def time(date) = Time.at(date.time_interval_since1970)

    def failed(what, message)
      @log.error(message.to_s, public: "The calendars refused to #{what}.")
      nil
    end
  end
end
