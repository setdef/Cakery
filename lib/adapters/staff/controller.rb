# frozen_string_literal: true

module Bakery
  module Controllers
    # What somebody hears of on this device while the app is closed.
    class Reminders
      # `see` answers _SeesReminders, `staff` _RemindsStaff, and `links` _ReadsLinks, for those that the app puts into calendars.
      def initialize(see, staff, links)
        @see = see
        @staff = staff
        @links = links
      end

      def look = @see.look
      # Looks what there is to tell whoever is at work in the app.
      def look_at_due = @see.look_at_due
      # Somebody chose an order that isn't in the bakery that is open. They can have `several`.
      def miss(several) = @see.miss(several)

      # Whether somebody wants to hear of cakes that are done, and of pickups. The first time, the system asks them whether the app may.
      def cakes(wanted) = @staff.hear_of(:cakes, wanted)
      def pickups(wanted) = @staff.hear_of(:pickups, wanted)
      # So many hours before a pickup, as near to what somebody entered as makes sense. Nil leaves it as it is.
      def ahead(hours) = (@staff.ahead = hours * 60 if hours)

      # Does what somebody chose of the answers to what is due, by its id, or puts it away without one.
      def say(id, answer) = @staff.give(id, answer)
      def put_away(id) = @staff.put_away(id)
      # Somebody chose a link, such as that in the event of a pickup. It changes nothing.
      def follow(link) = @links.read(link)&.then { |order, _| @staff.follow(order) }
      # Somebody comes back to the app, and can have allowed notifications meanwhile, or refused them.
      def come_back = @staff.look
      # Calls the block once the system knows what is so now.
      def settle(&) = @staff.settle(&)

      # Each calls the block: when somebody chose otherwise, here or in the settings of the device, whenever something else can be due, with the
      # id of an order that somebody wants to see, where the bakery that is open doesn't have it, and when somebody answered a notification, for
      # which the system can have started the app.
      def when_changed(&) = @staff.when_changed(&)
      def when_told(&) = @staff.when_told(&)
      def when_opened(&) = @staff.when_opened(&)
      def when_missing(&) = @staff.when_missing(&)
      def when_answered(&) = @staff.when_answered(&)
    end

    # How the bakery is shared.
    class Sharing
      # `see` answers _SeesSharing, and `share` _SharesBakery.
      def initialize(see, share)
        @see = see
        @share = share
      end

      def look = @see.look
      # Looks for what is new, for somebody who asked. The block hears once that there is an outcome to see, and `give_up` waits for it no
      # longer.
      def look_now(&) = @see.look_now(&)
      def give_up = @see.give_up
      # Looks for what is new, and `at_once` when somebody comes back to the app or a notification
      # came. The block is called once what is new is here, or it can't be reached.
      def look_again(at_once: false, &) = @share.look_again(at_once:, &)

      # Begins to share. The block hears once, when the bakery can be shown, or somebody has to choose how to begin.
      def start(&) = @see.start(&)
      # Waits for word from elsewhere no longer.
      def stop_looking = @share.stop_looking
      def stop = @share.stop

      # Somebody has seen what the news says, as in the settings.
      def seen = @share.seen
      # Does what the button of the news says.
      def go_ahead = @share.go_ahead
      # Calls the block when there is other news.
      def watch(&) = @share.watch(&)
    end

    # Who works in the bakery.
    class People
      # `see` answers _SeesPeople, and `together` _WorksTogether.
      def initialize(see, together)
        @see = see
        @together = together
      end

      def look = @see.look
      # Nobody was invited after all, by why (Invitations.why).
      def not_invited(why) = @see.not_invited(why)
      # What the others call whoever has this device.
      def name(name) = @together.call_me(name)
    end
  end
end
