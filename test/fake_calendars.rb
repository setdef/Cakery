# frozen_string_literal: true

require_relative "../lib/bakery/pickups/keep_pickups"

# The calendars of an Apple Account, which each of its devices sees once it has synced. A test
# syncs by hand: `Account#sync` gives every device what the others wrote.
class FakeCalendars
  # What a device has of them: its calendars, and its events by their keys, each a KeptEvent with
  # a note that somebody added to it.
  Event = Data.define(:kept, :note)

  attr_reader :memory, :events_by_key, :calendar_list, :asked, :searches
  attr_accessor :standing, :says

  # With `keys_of_its_own`, this device reads other keys for the events than another does, which
  # come in another order, as a calendar of Exchange has it between an iPhone and a Mac.
  def initialize(standing: :allowed, calendars: [["home", "Home"], ["work", "Work"]], keys_of_its_own: false)
    @keys_of_its_own = keys_of_its_own
    @standing = standing
    @says = :allowed
    @calendar_list = calendars.map { |id, title| Bakery::DeviceCalendars::Calendar.new(id, title, "iCloud") }
    @events_by_key = {}
    @memory = {}
    @asked = 0
    @searches = 0
    @keys = 0
    @written = []
    @waiting = []
  end

  def memory=(memory)
    @memory = memory
  end

  def look = yield(standing)

  def ask
    if standing == :unasked
      @asked += 1
      @standing = says
    end
    yield
  end

  def list = calendar_list
  def make = "made".tap { |id| @calendar_list += [Bakery::DeviceCalendars::Calendar.new(id, "Bakery Pickups", "iCloud")] unless list.any? { |one| one.id == id } }
  def delete_empty(calendar) = events_by_key.values.any? { |one| one.kept.calendar == calendar } || @calendar_list.reject! { |one| one.id == calendar }

  # It searches elsewhere, so what it found comes later, as it was when somebody asked.
  def events(from, to)
    @searches += 1
    found = events_by_key.values.map(&:kept).select { |one| one.starts.between?(from, to) }.map { |one| one.with(key: here(one.key)) }
    soon { yield found }
  end

  # The system says that the calendars have others, as after a sync or a change by hand.
  def changed = @changed&.call

  def add(calendar, choice, id, event)
    key = "#{object_id}-#{@keys += 1}"
    write(Event.new(Bakery::DeviceCalendars::KeptEvent.new(key, event.order, choice, calendar, event.title, event.starts, event.ends, id, ""), nil))
  end

  def change(kept, calendar, choice, id, event)
    one = events_by_key.fetch(here(kept.key))
    write(one.with(kept: one.kept.with(calendar:, choice:, id:, title: event.title, starts: event.starts, ends: event.ends)))
  end

  def remove(kept)
    key = here(kept.key)
    events_by_key.delete(key) and @written << [key, nil]
  end

  # Somebody does this by hand, in the calendar app.
  def by_hand(key, note: nil, **parts) = events_by_key.fetch(key).then { |one| write(Event.new(one.kept.with(added: note || one.kept.added, **parts), note || one.note)) }

  def soon(&block) = @waiting << block
  def when_changed(&block) = @changed = block

  # Does the first of what waits.
  def step = @waiting.shift.call

  # Does what waits.
  def run = (@waiting.shift.call while @waiting.any?)

  # What this device wrote since the last sync.
  def take_written = @written.slice!(0..)

  def sync_in(written, calendars)
    written.each { |key, event| event ? events_by_key[key] = event : events_by_key.delete(key) }
    @calendar_list |= calendars
    @changed&.call
  end

  private

  # The key of an event as this device reads it, of the one that all devices share, and back.
  def here(key) = @keys_of_its_own ? key.tr("0123456789", "9876543210") : key

  def write(event)
    events_by_key[event.kept.key] = event
    @written << [event.kept.key, event]
  end
end
