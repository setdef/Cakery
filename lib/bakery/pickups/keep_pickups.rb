# frozen_string_literal: true

require_relative "boundary"
require_relative "mirror_pickups"

module Bakery
  # An owner has the pickups that are still to come in a calendar of theirs, each there once,
  # however many devices they have. The bakery has whether that is on, so turning it off on one
  # device turns it off on all. MirrorPickups puts them there.
  class KeepPickups
    # How it stands on this device: :off, :keeping, :unasked, :refused, :elsewhere, or :gone, as
    # MirrorPickups#keep has the last two.
    attr_reader :state

    # `calendars` are those of this device, as DeviceCalendars says, or nil where the app can't
    # have pickups in one. `words` is as MirrorPickups has it.
    def initialize(calendars, words = nil)
      @words = words
      @calendars = calendars || DeviceCalendars::None
      @state = :off
      @calendars.when_changed { settle }
    end

    # Calls the block when it stands otherwise.
    def when_told(&block) = @told = block

    # The Records of the bakery that is open from now on, or nil for none. Nothing is done for the bakery of
    # another's.
    def about(records, owner: true)
      @records = records
      @owner = owner
      @said = nil
      watch(records) if records
      look
    end

    # Whether the app can have pickups in a calendar at all.
    def possible? = !@calendars.equal?(DeviceCalendars::None)
    # Whether nobody has been asked whether the app may see the calendars, somebody refused that,
    # or it may.
    def unasked? = @standing == :unasked
    def refused? = @standing == :refused
    def allowed? = @standing == :allowed
    def owner? = !@records.nil? && @owner == true
    def on? = @records&.settings&.calendar&.on || false
    def calendars = @standing == :allowed ? @calendars.list : [] #: Array[DeviceCalendars::Calendar]

    # The Calendar that this device puts them into, or nil.
    def calendar
      id = @records&.settings&.calendar&.id or return
      here = @calendars.memory["calendars"].to_h[id]
      calendars.find { |one| one.id == here }
    end

    # Looks whether the app may see the calendars, and then at what is in them. Say so when
    # somebody comes back to the app, since they can have changed that elsewhere.
    def look
      @calendars.look do |standing|
        @standing = standing
        settle
      end
    end

    # Asks somebody whether the app may see the calendars. The block is called once they answered.
    def ask(&done)
      @calendars.ask do
        look
        done&.call
      end
    end

    # Somebody turns it on. This asks for leave where nobody has been asked, and calls the block once there is a calendar to
    # choose. It is on once they have chosen one.
    def offer(&choose)
      return choose.call if allowed?

      ask { choose.call if allowed? }
    end

    # Has all of them in a calendar, by its id, from now on, and moves what is in another one there.
    # `made` says that the app made it.
    def choose(id, made: false)
      records = @records or return
      return unless owner? && @standing == :allowed
      return settle if on? && calendar&.id == id

      settings = records.settings
      chosen = settings.next_id
      memory = @calendars.memory
      @calendars.memory = { **memory, "calendars" => { **memory["calendars"].to_h, chosen => id }, "kept" => true }
      records.acts.act("Calendar of Pickups") { settings.save_calendar(settings.calendar.moved(chosen, made:)) }
      settle
    end

    def choose_new = @calendars.make&.then { |id| choose(id, made: true) }

    def turn_off
      records = @records
      records.acts.act("Pickups Off the Calendar") { records.settings.save_calendar_off } if records && owner?
      settle
    end

    # Puts into the calendars what is so, once whatever goes on now is over.
    def settle
      return @told&.call unless possible? && owner?
      return @again = true if @waiting

      @waiting = true
      @calendars.soon { reconcile }
    end

    private

    # A change that has nothing for the calendars doesn't search them, which takes a while.
    def watch(records)
      records.bell.watch { |what| settle if @records.equal?(records) && what != :pantry && MirrorPickups.says(records) != @said }
    end

    def reconcile
      records = @records or return finish(@state)
      on = records.settings.calendar.on
      @said = MirrorPickups.says(records)
      # Nobody has ever had them in a calendar, or nothing has been heard of it here yet. A bakery
      # that took the place of one that did still has to take them away.
      return finish(:off) if on.nil? && !@calendars.memory["kept"]

      standing = @standing
      return finish(on && standing ? standing : :off) unless standing == :allowed

      words = @words or raise ArgumentError, "nothing says what an event is called"
      mirror = MirrorPickups.new(@calendars, words, orders: records.orders, settings: records.settings, clock: records.clock)
      @calendars.events(*mirror.span(on)) { |events| put(mirror, events, records, on) }
    end

    # The search takes a while, and somebody can have gone to another bakery meanwhile, or turned it
    # off or on.
    def put(mirror, events, records, on)
      return finish(@state) unless events && records.equal?(@records) && records.settings.calendar.on == on
      return finish(mirror.keep(events)) if on

      mirror.take_away(events)
      finish(:off)
    end

    def finish(state)
      @state = state
      @waiting = false
      @told&.call
      return unless @again

      @again = false
      settle
    end
  end
end
