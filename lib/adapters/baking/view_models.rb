# frozen_string_literal: true

require_relative "../orders/view_models"

module Bakery
  module ViewModels
    # A cake in the oven: the phase that it is in, how long it needs, how much of it is done, from 0 to 1, how it
    # stands in one text, and that with the customer, for a glance and as somebody says it.
    class RackRow < Data.define(*OrderRow.members, :phase, :left, :progress, :state, :glance, :spoken)
      def paid? = paid
    end

    # An order in the plan of a day, with when each part of the work on it begins, by the name of that.
    class DayRow < Data.define(*OrderRow.members, :begins)
      def paid? = paid
    end

    # How full a day is: its name, how many tiers are ordered, also in words, how many there is time for, from how many
    # on it is nearly full, and all of that as somebody says it.
    class DayCard < Data.define(:name, :tiers, :ordered, :room, :tight_at, :spoken)
    end

    # A part of the baking, for the next cake: what stands before the amount and after it, the amount, or nothing where
    # the oven leaves it out, what is common, what to write there, and all that a wheel has, with the place of what is so.
    class OvenDial < Data.define(:name, :caption, :unit, :amount, :common, :hint, :choices, :choice)
    end

    # What bakes. `title` has the time, `racks` a RackRow for each cake, `next_out` that of the one that is done next, or nil, and `timer` how
    # long that takes, for whoever waits for it. `empty` is what to say in the place of the racks. A cake can go in whose order is among
    # those that it `takes`, by their ids, and the next one while it is `ready`. `dials` has an OvenDial for each part of the baking, and
    # `refusal` what to say of what somebody typed last, where the oven can't bake by that, or nil.
    class Baking < Struct.new(:title, :racks, :next_out, :timer, :empty, :takes, :ready, :dials, :refusal)
    end

    # That, with an OrderRow for each cake that waits, what to say in the place of none, and the ids of all orders that are here.
    class OvenRoom < Struct.new(*Baking.members, :waiting, :none_waits, :there)
    end

    # The day that somebody chose, by its `date` and as a `heading`, and which day is `today`. `lines` has a DayRow for each order, with a
    # column for each of the `tasks`, `there` the ids of these, and `nothing` what to say in the place of none, or nil. `cards` has a DayCard
    # for each day that the screen shows. An order can go to another day while it is `movable`, and a new one is for `pickup`.
    class DayPlan < Struct.new(:date, :today, :heading, :lines, :tasks, :there, :nothing, :cards, :movable, :pickup)
    end

    # The plan of a day in lines to print, the same as a text to send, and what to call it.
    class PlanSheet < Struct.new(:title, :lines, :text)
    end

    # The mark of each day that has orders, :full or :some, by its date, and the days that have another one than the last time.
    class Marks < Struct.new(:marks, :changed)
    end

    # What comes next today: the day, or what an owner has to know of the sharing before that, the orders by what there is to do for them,
    # and what to say in the place of none, or nil.
    class Today < Struct.new(:note, :steps, :nothing)
    end
  end
end
