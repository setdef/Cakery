# frozen_string_literal: true

module Bakery
  module Controllers
    # How the bakery works.
    class Settings
      # `see` answers _LooksAgain, `set_up` _SetsUpShop, and `sample` _DeletesSample.
      def initialize(see, set_up, sample)
        @see = see
        @set_up = set_up
        @sample = sample
      end

      def look = @see.look
      # A bakery without a name keeps the one that it has.
      def name(name) = @set_up.rename(name)
      # Sets a number, by its name, as near to what somebody entered as makes sense. Nil leaves it as it is. A price comes in dollars.
      def number(name, number)
        return unless number

        @set_up.set_number(name, @set_up.money.include?(name) ? (number * 100).round : number)
      end

      def delete_sample = @sample.call
    end

    # The bakery that somebody is at work in.
    class AtWork
      # `see` answers _SeesAtWork, `clock` _LooksAgain, and `beginning` _BeginsBakery.
      def initialize(see, clock, beginning)
        @see = see
        @clock = clock
        @beginning = beginning
      end

      def look = @see.look
      # Somebody is about to begin an order, or a showpiece, with what they chose already.
      def look_for_draft(like: nil, showpiece: nil, **) = @see.look_for_draft(like: !(like || showpiece).nil?)
      # Somebody looks at the clock, by which a cake can have got done.
      def look_at_the_clock = @clock.look
      # Puts back the first flavors and shelves, for a bakery that lost them.
      def put_back_beginnings = @beginning.put_back
    end

    # The bakery of this device, from before it is open.
    class Opening
      # `see` answers _SeesOpening, and `bakery` _GoesToBakery.
      def initialize(see, bakery)
        @see = see
        @bakery = bakery
      end

      def look = @see.look
      # Opens it, does what somebody chose of a question and opens it again, and begins one as they chose. Each leaves a question where the
      # bakery isn't open then.
      def open = @see.open
      def answer(choice) = @see.answer(choice)
      def begin_with(choice) = @see.begin_with(choice)
      # Something else went wrong as the app opened.
      def fault(error) = @see.fault(error)
      # Somebody has no bakery yet, with the text that is the `beginning` of a ViewModels::Sharing.
      def welcome(text) = @see.welcome(text)
      # Does a little of what lets the bakery open quickly the next time, in some 10 ms. Call it every so often once the bakery is open.
      def prepare = @see.prepare

      # Goes to another bakery, by its id. Then `open` it.
      def go_to(id) = @bakery.go_to(id)
      # Calls the block once somebody is no longer in the bakery that is open. Then `open` theirs.
      def when_ended(&) = @bakery.when_ended(&)
      # Looks whether somebody has yet to hear something of a bakery of another's. Ask as the bakery opens, and whenever there is other news
      # of the sharing.
      def hear = @see.hear

      # Lets somebody into the bakery of an invitation that they opened, as the system handed it over, and out of the one that is open. The
      # block is called once the other waits for `open`, or there is a refusal.
      def accept(invitation, &) = @see.accept(invitation, &)
      def about_to_leave = @see.about_to_leave
      def leave(&) = @see.leave(&)

      # What copies of a day are called, what to ask for the password of the one at a path, and what to ask before that takes the place of what
      # there is.
      def name_copies(date) = @see.name_copies(date)
      def ask_password(path) = @see.ask_password(path, File.basename(path))
      def about_to_bring_back(path) = @see.about_to_bring_back(File.basename(path))

      # Calls the block after each change that couldn't be kept.
      def when_not_kept(&) = @see.when_not_kept(&)
    end

    # A copy that is being made or brought back.
    class CopyOnItsWay
      # `wait` answers _WaitsForCopy.
      def initialize(wait) = @wait = wait
      def look = @wait.look
      # Does as much as nobody notices, so that a screen needn't come and go for a small copy.
      def begin = @wait.begin
      # Does a little of it. Call it every so often, for as long as there is more.
      def go_on = @wait.go_on
      # Ends it, and leaves nothing of it.
      def stop = @wait.stop
    end

    # The password that somebody makes up for a copy, which they type twice. Nothing of it stays once
    # the copy is being locked, or once somebody lets go of it.
    class NewPassword
      # `lock` answers _LocksCopy.
      def initialize(lock) = @lock = lock
      def look = @lock.look
      def first(password)
        @lock.first = password
      end

      def again(password)
        @lock.again = password
      end

      def let_go = @lock.let_go
    end
  end
end
