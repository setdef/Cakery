# frozen_string_literal: true

module Bakery
  module Output
    # A cake in the oven: the kind of the phase that it is in, with how much of that, or nil once it is done, how many
    # minutes are left, and how much of it is done, from 0 to 1.
    class Batch < Data.define(:order, :kind, :amount, :left, :progress)
    end

    # A part of the baking: its kind, how much there is of it, or nil where the oven leaves it out, the amounts
    # that are common, and all that somebody can choose from who can't write a number.
    class OvenPart < Data.define(:kind, :amount, :common, :offers)
    end

    # A part of the work of a day, on an order.
    class PlanTask < Data.define(:kind, :at, :done, :order)
    end

    # When a part of the work on an order begins, whether that is on another day than its pickup, and
    # whether it is done.
    class Begins < Data.define(:at, :another_day, :done)
    end

    # How much is to bake on a day, how much there is time for, and from how many tiers on it is nearly full.
    class DayTold < Data.define(:date, :tiers, :room, :full, :tight_at)
    end

    # The oven at a time: each Batch, the one that is done next, or nil, the ids of the orders whose cakes can go in now, the first
    # first, and an OvenPart for each part of the baking.
    class Baking < Data.define(:now, :racks, :next_out, :takes, :parts)
    end

    # That, with the orders that wait for it, and the ids of all orders that are in it or wait.
    class Oven < Data.define(:baking, :waiting, :there)
    end

    # The day that somebody plans, a DayTold: which day today is, when an order for the day is picked up until somebody says otherwise,
    # each order with a Begins for each of the `tasks`, by the name of that, and a DayTold for each of some `days`. `coming` is whether
    # more of the bakery is on its way.
    class Plan < Data.define(:day, :today, :pickup, :orders, :tasks, :days, :may_change, :coming)
    end

    # The plan of a day to print or to send, with each PlanTask.
    class PlanSheet < Data.define(:day, :tasks)
    end

    # The days that have orders, each with whether it is full, and those that have another mark than the last time.
    class Marks < Data.define(:full, :changed)
    end

    # What comes next at a time: the News that an owner has to know before that, or nil, the orders by the name of their stage, with what
    # waits at the counter first, whether nobody has ever ordered, whether more of the bakery can still come, and the News of one that
    # is on its way, or nil.
    class Today < Data.define(:now, :headline, :stages, :unopened, :may_change, :to_come, :arriving)
    end
  end
end
