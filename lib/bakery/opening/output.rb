# frozen_string_literal: true

module Bakery
  module Output
    # A number that staff set, by its name in SetUpShop, how far it can go, and whether it is an amount of money, in cents.
    class Setting < Data.define(:name, :number, :lowest, :highest, :money)
    end

    # Why the bakery can't open, as OpenBakery::Trouble has it, and for an owner who can get there, the `place` where all of it is, and
    # the folder that what can't be read goes to. Otherwise these are nil.
    class Unopened < Data.define(:kind, :reason, :place, :aside)
    end

    # A bakery that somebody can go to: its id, or nil for the one that belongs to whoever has this
    # device, what it is called, and whether it is the one that is open.
    class Place < Data.define(:id, :name, :here)
    end

    # What somebody has yet to hear of a bakery of another's: what it is called, whether they are out of it, or may only look by now,
    # and what they did that never got there, each an act and its time.
    class Word < Data.define(:name, :out, :lost)
    end

    # A copy that is being made or brought back, by its `kind`: :copying, :locking, :fetching, or :bringing_back. It has whether there is
    # `more` to do, how much is `done`, from 0 to 1, whether files of it have yet to come, how many are here, and of how many, or nil, whether
    # a password is to be worked on first, why there is nothing to show for it, a Reason, or nil, and whether another password may do.
    class Copy < Data.define(:kind, :more, :done, :fetching, :files, :locked, :trouble, :wrong_password)
    end

    # The bakery of this device, from before it is open: whether it `takes_long` to open, whether it is `open`, each Place that there is to go
    # to, where all of it is, for an owner who can get there, or nil, whether whoever has this device may copy it and bring a copy back,
    # whether they can lock one with a password, and whether they can open one that is locked.
    class Opening < Data.define(:takes_long, :open, :places, :place, :copyable, :lockable, :opens_locked)
    end

    # The bakery that somebody is at work in: what it is called, whether they may change it, and the id of an order that the last change was
    # about, or nil.
    class AtWork < Data.define(:name, :may_change, :changed_order)
    end

    # How the bakery works: its name, whether it has some of the `sample`, and each Setting of how much there is time and room for, of what it
    # asks for its cakes, and of what a rush adds.
    class Settings < Data.define(:name, :sample, :work, :prices, :rush)
    end
  end
end
