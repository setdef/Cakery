# frozen_string_literal: true

require "digest"
require_relative "boundary"
require_relative "../baking/answer_for_cake"
require_relative "../common/telling"

module Bakery
  # Whoever has this device hears that a cake is done, and of each pickup some time before it, also
  # while the app is closed. They choose which of these on each device, and nobody hears anything
  # before that.
  #
  # The system says each at its time, so it has to have them beforehand. What it should say is
  # worked out from the orders anew after each change, whoever made it and on whichever device, and
  # the system is told all of it. So no act has to remember what it makes wrong.
  #
  # `system` shows them. It answers these, and calls each block on the main thread:
  #
  # - `kinds=(kinds)` hears once, before anything else, how to show each kind of them, as a NotificationKind.
  # - `wishes` gives what somebody chose on this device, as `wishes=` got it, or an empty Hash.
  # - `look` gives its block how it stands: :allowed, :refused, or :unasked.
  # - `ask` asks somebody whether the app may, where nobody has asked them yet, and then calls its
  #   block.
  # - `keep(reminders)` has it say these at their times, and no others. One whose time has gone by
  #   can stay on the screen, and any other goes from there. The block is called once that is so.
  # - `when_answered` has its block get the id of a Reminder, what somebody chose of its answers or
  #   :open, and what to call once that is done.
  # - `when_due` has its block get the id of a Reminder whose time has come while somebody is at work in
  #   the app. The system then shows nothing, since the app tells them itself.
  #
  # `words` presents them. `answers(answers)` gives what stands on the button for each answer, `hidden(group)` what
  # the system says while it hides the text, and `cake_done`, `pickup_soon(pickup, at)`, and `to_find(found)`, of an
  # Output::ToFind, what a reminder says.
  class RemindStaff
    # What the system is to say `at` a time, about an order by its id. With `by_clock`, that is a
    # time on the clock at the bakery, and otherwise a moment. Another time or text makes it another
    # reminder, with another `id`.
    Reminder = Data.define(:kind, :order, :at, :by_clock, :title, :text)

    class Reminder
      def id = [order, kind, Digest::SHA256.hexdigest([at.to_i, title, text].join("\n"))[0, 12]].join(" ")
    end

    # Something to be reminded of: the `group` whose notifications the system stacks, the `answers` that somebody can give without
    # opening the app, and whether it is `urgent`, so that it can't wait for somebody who asked not to be disturbed.
    Kind = Data.define(:group, :answers, :urgent)

    DONE = Kind.new("cakes", AnswerForCake::ANSWERS, true)
    # Somebody who may only look can't say any of that.
    KINDS = { "cake" => DONE, "cake to look at" => DONE.with(answers: []), "pickup" => Kind.new("pickups", [], false) }.freeze

    # What somebody can choose to hear of, and until they do, how many minutes before a pickup.
    WISHES = { cakes: false, pickups: false, ahead: 60 }.freeze
    # In minutes. Two weeks are as far as the other settings go.
    AHEAD = 1..(14 * 24 * 60)
    # How many the system has at once, those that come first. The others follow in time, as long as
    # somebody opens the app now and then. After years of orders, each change would otherwise take
    # longer than an act may.
    MOST = 60
    # How long one can stay on the screen after its time, in seconds.
    A_DAY = 24 * 60 * 60

    # How the system shows each kind, by its name.
    def self.kinds(words) = KINDS.transform_values { |kind| NotificationKind.new(group: kind.group, answers: words.answers(kind.answers), hidden: words.hidden(kind.group), urgent: kind.urgent) }

    # With no `system`, the app can't show any, and needs no `words`.
    def initialize(system, words = nil)
      @system = system
      @words = words
      @unanswered = []
      @here = []
      @wishes = WISHES
      return unless system && words

      system.kinds = RemindStaff.kinds(words)
      @wishes = WISHES.merge(system.wishes.transform_keys(&:to_sym).slice(*WISHES.keys))
      system.when_answered do |id, answer, done|
        answer(id, answer, done)
        @heard&.call
      end
      system.when_due do |id|
        @here |= [id]
        # The clock has moved the cake on by now.
        @records&.orders&.look_at_the_clock
      end
      look
    end

    # Remembers how to undo what somebody answers, once there is a screen to undo it at. Nothing does before that.
    attr_writer :history

    # Calls the block when somebody chose otherwise, or allowed or refused it in the settings of the
    # device. A screen that asks for that takes the place of the one before, and so it is with the block
    # of `when_opened`.
    def when_changed(&block) = @changed = block

    # Somebody wants to see an order, by its id. The block of `when_opened` gets it once there is a
    # bakery and a screen.
    def show(order)
      @wanted = order
      @linked = false
      show_wanted
    end

    # Somebody chose a link to an order. Where the bakery that is open doesn't have it, the block of
    # `when_missing` hears of that, so set it before that of `when_opened`.
    def follow(order)
      @wanted = order
      @linked = true
      show_wanted
    end

    def when_missing(&block) = @missing = block

    # Calls the block with the id of an order that somebody wants to see, also when that was what
    # started the app.
    def when_opened(&block)
      @opened = block
      show_wanted
    end

    # Calls the block when somebody answers a reminder, since the system can have started
    # the app for that alone, with no screen that opens the bakery.
    def when_answered(&block) = @heard = block

    # What to tell whoever is at work in the app: the Reminders whose time came meanwhile, each with its
    # order, until somebody has seen to it or put it away. The block of `when_told` is called whenever
    # these can be others.
    def due
      records = @records
      return [] unless records && @here.any?

      reminders.select { |one| @here.include?(one.id) && one.at <= records.clock.now }.filter_map { |one| records.orders.find(one.order)&.then { |order| [one, order] } }
    end

    # What somebody can answer to one of them.
    def answers(reminder) = KINDS.fetch(reminder.kind).answers
    def when_told(&block) = @tell_here = block
    def put_away(id)
      @here -= [id]
      @tell_here&.call
    end

    # Does what somebody chose in the app of the answers that a reminder has.
    def give(id, answer) = answer(id, answer, -> {})

    # The Records of the bakery that is open from now on, or nil for none. Nobody hears of another one, whose screens
    # are gone too.
    def about(records)
      return if @told && records.equal?(@records)

      @told = true
      @records = records
      @history = @changed = @opened = @missing = @tell_here = nil
      records&.bell&.watch { |what| settle if @records.equal?(records) && what != :pantry }
      settle
      @unanswered.shift(@unanswered.size).each { |id, answer, finish| answer(id, answer, finish) } if records
    end

    # Whether the app can show any here, and whether somebody has refused that. The system asks nobody
    # for an app that it doesn't take for one, such as one that isn't signed.
    def possible? = @system ? !(@asked && @standing == :unasked) : false
    def refused? = @standing == :refused

    # Whether some orders are of the sample, of which nobody hears.
    def sample? = @records&.orders&.samples&.any? || false

    # Whether somebody hears of `:cakes` or `:pickups`, and how many minutes before a pickup.
    def hears_of?(what) = @standing == :allowed && @wishes.fetch(what)
    def ahead = @wishes.fetch(:ahead)

    # Somebody chooses that. The first time, the system asks them whether the app may. When they say
    # no, their choice counts once they allow it in the settings of the device.
    def hear_of(what, wanted)
      system = @system or return
      wish(what => wanted)
      return tell if !wanted || @standing == :allowed

      system.ask do
        @asked = true
        find_out { tell }
      end
    end

    def ahead=(minutes)
      wish(ahead: minutes.round.clamp(AHEAD))
      tell
    end

    # Looks whether the system lets the app. Say so when somebody comes back to the app, since they
    # can have changed that elsewhere.
    def look = find_out { |before| @standing == before ? settle : tell }

    # What there is to say from now on, and what can still be on the screen, by the time.
    def reminders
      return [] unless (records = @records) && (words = @words)

      now = records.clock.now
      orders = records.orders
      found = orders.unfinished.reject { |order| orders.sample?(order.id) }.flat_map { |order| [done(records, order), pickup(order)].compact }
      past, ahead = found.select { |_, _, at| at > now - A_DAY }.sort_by(&:last).partition { |_, _, at| at <= now }
      [*past, *ahead.first(MOST)].map { |kind, order, at| reminder(words, kind, order, at) }
    end

    # Has the system know what is so now, and calls the block once it does. Until a bakery is open,
    # what the system knows from the last time is all that anybody knows.
    def settle(&done)
      system = @system
      return done&.call unless system && @told

      system.keep(reminders, &done)
      @tell_here&.call
    end

    private

    # Finds out whether the system lets the app. The block gets how it stood before.
    def find_out
      @system&.look do |standing|
        before = @standing
        @standing = standing
        yield before
      end
    end

    def wish(some)
      @wishes = { **@wishes, **some }
      @system&.wishes = @wishes.transform_keys(&:to_s)
    end

    def tell
      settle
      @changed&.call
    end

    # The kind, the order, and the time of what somebody hears of its cake, and of its pickup, or nil.
    def done(records, order) = ([records.staff.may_change? ? "cake" : "cake to look at", order, order.work.done_at] if hears_of?(:cakes) && records.orders.in_oven?(order.id))
    def pickup(order) = (["pickup", order, order.pickup - (ahead * 60)] if hears_of?(:pickups))

    # Anybody can read it, on a locked screen too.
    def reminder(words, kind, order, at)
      by_clock = kind == "pickup"
      Reminder.new(kind:, order: order.id, at:, by_clock:, title: by_clock ? words.pickup_soon(order.pickup, at) : words.cake_done, text: words.to_find(Telling.to_find(order)))
    end

    # Does what somebody chose on a reminder, unless that has changed meanwhile, and calls `finish`
    # once the system knows what is so then. An answer that started the app waits for the bakery.
    def answer(id, answer, finish)
      records = @records or return @unanswered << [id, answer, finish]
      order = id.split.first.to_s
      if answer == :open
        show(order)
      else
        AnswerForCake.new(orders: records.orders, clock: records.clock, permission: records.staff, acts: records.acts(@history)).answer(order, answer.to_s)
      end
    ensure
      settle(&finish) if records
    end

    def show_wanted
      return unless (order = @wanted) && (records = @records) && (opened = @opened)

      @wanted = nil
      return opened.call(order) if records.orders.there?(order)

      @missing&.call if @linked
    end
  end
end
