# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# How the bakery talks to EventKit, against a store that stands in. No test here makes an
# EKEventStore, so none sees a calendar.
require "minitest/autorun"
require_relative "../lib/main/core"
require_relative "../lib/devices/pickup_calendars"
require_relative "nothing_unheard"

class PickupCalendarsTest < Minitest::Test
  LINKS = Bakery::CalendarMark.new

  # What the adapter asks of an EKEventStore.
  class Store
    Source = Data.define(:title)
    Calendar = Struct.new(:calendar_identifier, :title, :source, :writable) do
      def allows_content_modifications? = writable
    end
    Event = Struct.new(:title, :start_date, :end_date, :time_zone, :url, :calendar, :notes, :calendar_item_identifier, :location, :structured_location, :availability, :alarms, :attendees, :repeats) do
      def add_alarm(alarm) = (self.alarms = [*alarms, alarm])
      def has_attendees? = !attendees.nil?
      def has_recurrence_rules? = !repeats.nil?
    end

    # An EKAlarm, which each event needs a copy of.
    Alarm = Data.define(:says) do
      def copy = with
    end

    attr_reader :calendars, :events
    # What it refuses to save: the block says it of an event.
    attr_writer :refuses

    def initialize
      @calendars = [Calendar.new("home", "Home", Source.new("iCloud"), true), Calendar.new("holidays", "Holidays", Source.new("Subscribed"), false)]
      @events = []
      @saved = 0
    end

    def calendars_for_entity_type(_type) = calendars
    def calendar_with_identifier(id) = calendars.find { |one| one.calendar_identifier == id }
    def default_calendar_for_new_events = calendars.first
    def predicate_for_events_with_start_date(from, end_date:, calendars:) = [from.time_interval_since1970, end_date.time_interval_since1970, calendars]

    # As EventKit does, a longer search gives the first four years without a word.
    def events_matching_predicate((from, to, among))
      to = [to, from + (4 * 365 * 24 * 3600)].min
      events.select { |one| one.start_date.time_interval_since1970.between?(from, to) && (among.nil? || among.include?(one.calendar)) }
    end

    def save_event(event, span:)
      raise Step::Error.new("It can’t go there.", domain: "EKErrorDomain", code: 1) if @refuses&.call(event)

      events << event.tap { event.calendar_item_identifier = "event-#{@saved += 1}" } unless events.any? { |one| one.equal?(event) }
    end

    def remove_event(event, span:) = events.delete_if { |one| one.equal?(event) }
    def save_calendar(calendar, commit:) = calendars << calendar.tap { calendar.calendar_identifier = "made" }
    def remove_calendar(calendar, commit:) = calendars.delete(calendar)
  end

  class Settings
    def initialize = @kept = {}
    def string_for_key(key) = @kept[key]
    def set_object(value, for_key:) = @kept[for_key] = value
  end

  PICKUP = Time.new(2027, 3, 2, 16)

  def setup
    @store = Store.new
    @waiting = []
    @calendars = Bakery::PickupCalendars.new(@store, Settings.new, trial: Bakery::Trial.new, links: LINKS, elsewhere: ->(&work) { @waiting << work }, back: ->(&work) { work.call }, status: -> { 3 }, new_event: ->(_store) { Store::Event.new }, new_calendar: ->(_store) { Store::Calendar.new(nil, nil, nil, true) })
  end

  def event(title = "Pickup: two tiers", starts = PICKUP) = Bakery::PickupEvent.new("abc123", title, starts, starts + 1800)
  # Has the search done that waits to be, and returns what it found.
  def search(from, to)
    found = nil
    @calendars.events(from, to) { |events| found = events }
    @waiting.shift.call
    found
  end

  def found = search(PICKUP - 3600, PICKUP + (4 * 365 * 24 * 3600))

  def test_an_event_has_the_title_the_time_without_a_zone_and_the_mark_and_no_notes
    @calendars.add("home", "c1", "1one", event)
    written = @store.events.first

    assert_equal ["Pickup: two tiers", nil, nil, "com.setdef.step.example.bakery:pickup/abc123?choice=c1&event=1one"],
                 [written.title, written.time_zone, written.notes, written.url.absolute_string.to_s]
    assert_equal [Bakery::DeviceCalendars::KeptEvent.new("event-1", "abc123", "c1", "home", "Pickup: two tiers", PICKUP, PICKUP + 1800, "1one", '["", "", 0]')], found
  end

  def test_only_an_event_with_the_app_s_mark_is_the_app_s
    @calendars.add("home", "c1", "1one", event)
    theirs = Store::Event.new("Dentist", @store.events.first.start_date, @store.events.first.end_date, nil, Step::NSURL.url_with_string("https://example.com/pickup/abc123"), @store.calendars.first)
    @store.events << theirs << theirs.dup.tap { |one| one.url = nil }

    assert_equal ["abc123"], found.map(&:order)
    added = theirs.dup.tap { |one| one.url = Step::NSURL.url_with_string(LINKS.added("zzz")) }
    @store.events << added

    assert_equal [["abc123", "c1"], ["zzz", nil]], found.map { |one| [one.order, one.choice] }
  end

  def test_a_change_keeps_what_somebody_added_and_moves_only_where_it_should
    @calendars.add("home", "c1", "1one", event)
    @store.events.first.notes = "Bring the van"
    @store.calendars << Store::Calendar.new("work", "Work", Store::Source.new("iCloud"), true)
    @calendars.change(found.first, "work", "c2", "1one", event("Pickup: three tiers", PICKUP + 3600))

    assert_equal [["work", "c2", "Pickup: three tiers", PICKUP + 3600]], found.map { |one| [one.calendar, one.choice, one.title, one.starts] }
    assert_equal ["Bring the van", 1], [@store.events.first.notes, @store.events.size]
    @calendars.remove(found.first)

    assert_empty @store.events
  end

  def test_a_search_of_more_years_than_eventkit_takes_at_once_gives_them_all
    starts = [2027, 2031, 2034].map { |year| Time.new(year, 3, 2, 16) }
    starts.each.with_index { |at, number| @calendars.add("home", "c1", "1#{number}", event("Pickup", at)) }

    assert_equal starts, search(Time.new(2026, 1, 1), Time.new(2035, 1, 1)).map(&:starts).sort
  end

  # EventKit takes as long as it takes, and no act waits for it.
  def test_it_searches_elsewhere_and_a_search_that_fails_is_not_one_that_found_nothing
    found = []
    @calendars.events(PICKUP, PICKUP + 3600) { |events| found << events }

    assert_empty found
    @store.define_singleton_method(:events_matching_predicate) { |_predicate| raise "no" }
    @waiting.shift.call

    assert_equal [nil], found
  end

  # A store that refuses to move an event to a calendar of another account, and one that takes no
  # places on a map there.
  def moving(store: @store, map: true)
    @store.calendars << Store::Calendar.new("work", "Work", Store::Source.new("Exchange"), true)
    @calendars.add("home", "c1", "1one", event)
    theirs = @store.events.first
    theirs.notes = "Bring the van"
    theirs.location = "The Hall"
    theirs.structured_location = :place
    theirs.alarms = [Store::Alarm.new("an hour before")]
    store.refuses = ->(one) { (one.equal?(theirs) && one.calendar.title == "Work") || (!map && one.structured_location) }
    theirs
  end

  def move = @calendars.change(found.first, "work", "c2", "1one", event)

  def test_where_the_store_refuses_a_move_the_event_is_made_anew_there_with_what_somebody_added
    moving
    move

    assert_equal [["work", "c2", "1one"]], found.map { |one| [one.calendar, one.choice, one.id] }
    assert_equal [["Bring the van", "The Hall", :place, [Store::Alarm.new("an hour before")]]], @store.events.map { |one| [one.notes, one.location, one.structured_location, one.alarms] }
  end

  def test_a_calendar_that_takes_no_place_on_a_map_gets_the_name_of_the_place
    moving(map: false)
    @store.events.first.structured_location = :place
    move

    assert_equal [["work", "The Hall", nil]], @store.events.map { |one| [one.calendar.calendar_identifier, one.location, one.structured_location] }
  end

  def test_nothing_is_lost_where_the_event_cannot_be_made_anew_or_has_what_cannot_be_had
    theirs = moving
    @store.refuses = ->(one) { one.calendar.title == "Work" }
    move

    assert_equal [["home", "c1"]], found.map { |one| [one.calendar, one.choice] }
    assert_equal "Bring the van", theirs.notes
    theirs.attendees = ["somebody"]
    @store.refuses = ->(one) { one.equal?(theirs) && one.calendar.title == "Work" }
    move

    assert_equal [theirs], @store.events
    assert_equal ["home"], found.map(&:calendar)
  end

  # Saved there, and not yet taken away here: the next look finds two with one id.
  def test_a_move_that_fails_halfway_leaves_both
    moving
    @store.define_singleton_method(:remove_event) { |_event, span:| raise Step::Error.new("no", domain: "EKErrorDomain", code: 1) }
    move

    assert_equal [["home", "c1", "1one"], ["work", "c2", "1one"]], found.map { |one| [one.calendar, one.choice, one.id] }.sort
  end

  def test_the_calendar_that_the_app_makes_is_made_once_and_goes_only_while_it_is_empty
    assert_equal %w[made made], [@calendars.make, @calendars.make]
    assert_equal %w[Home Bakery\ Pickups], @calendars.list.map(&:title)
    @calendars.add("made", "c1", "1one", event)
    @calendars.delete_empty("made")
    @waiting.shift.call

    assert_equal 2, @calendars.list.size
    @calendars.remove(found.first)
    @calendars.delete_empty("made")
    @waiting.shift.call

    assert_equal %w[home], @calendars.list.map(&:id)
  end

  # Deleting a calendar takes all that is in it, so one event of theirs, however far off, keeps it.
  def test_the_app_s_calendar_stays_while_it_has_an_event_of_years_ago_or_years_ahead
    @calendars.make
    [2009, 2041].each do |year|
      @store.events.replace([Store::Event.new("Theirs", Step::NSDate.date_with_time_interval_since1970(Time.new(year, 3, 2).to_f), nil, nil, nil, @store.calendar_with_identifier("made"))])
      @calendars.delete_empty("made")
      @waiting.shift.call

      assert_equal %w[home made], @calendars.list.map(&:id), year.to_s
    end
    @store.events.clear
    @calendars.delete_empty("made")
    @waiting.shift.call

    assert_equal %w[home], @calendars.list.map(&:id)
  end

  def test_write_only_access_counts_as_none_and_what_a_device_remembers_stays
    stands = [0, 1, 2, 3, 4].map { |status| Bakery::PickupCalendars.new(@store, Settings.new, trial: Bakery::Trial.new, links: LINKS, status: -> { status }).then { |calendars| calendars.look { |standing| break standing } } }

    assert_equal %i[unasked refused refused allowed refused], stands
    @calendars.memory = { "calendars" => { "c1" => "home" }, "kept" => true }

    assert_equal({ "calendars" => { "c1" => "home" }, "kept" => true }, @calendars.memory)
  end
end
