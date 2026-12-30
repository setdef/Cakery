# frozen_string_literal: true

module Bakery
  module Output
    # What somebody should know before they promise a cake is one of the following. Most take no more to
    # say than their `kind`: :bake_anew, :baked_otherwise, :photo_damaged, or
    # :unasked, while nobody has asked the customer what they are allergic to.
    class Caution < Data.define(:kind)
    end

    # What another device wrote into a `field` of the order, and lost there. `writer` is a Worker, or nil
    # where only the owner has worked. `did` is :wrote, with the `value`; :chose, for what no word tells;
    # :emptied; or :unknown, for what this version of the app has no name for. The value of the piping is how elaborate it is, and the
    # most that there is.
    class Disagreement < Data.define(:writer, :did, :field, :value)
    end

    # Another customer has the same name.
    class Namesake < Data.define(:name, :phone)
    end

    # The `customer`, by name, is allergic to `dangers`, and the cake contains `found`.
    class Allergy < Data.define(:customer, :dangers, :found)
    end

    # The `customer` is allergic to `allergies`, and nobody has said whether the cake contains them, or
    # what the `unsaid` ingredients contain.
    class Doubt < Data.define(:customer, :allergies, :unsaid)
    end

    # Nobody has said what a tier of these flavors takes.
    class NoRecipe < Data.define(:flavors)
    end

    # The day has no room left, or is so many tiers over the room that it has.
    class Crowding < Data.define(:day, :room, :over)
    end

    # How an order stands: whether somebody has `taken` it into the book, or yet has to, what it is called, whether whoever has
    # this device may change it, what moves it on, or nil at its end, why that isn't possible now, as AdvanceOrder#hindrance has it,
    # or nil, its money in cents, and whether somebody can say that it is paid, or that it isn't. `answers` are what somebody can say of
    # its cake in the oven, as RunOven has them.
    class OrderNow < Data.define(:order, :label, :taken, :may_change, :act, :hindrance, :price, :received, :owed, :payable, :answers)
    end

    # All that somebody at the counter asks about an order: how it stands `now`, the `cautions` of what they should know before they promise
    # the cake, its OrderFacts, and its Bill.
    class OrderPage < Data.define(:now, :cautions, :facts, :bill)
    end

    # What somebody asks about an order at the counter, and what the kitchen has to know. `asked` is whether somebody has asked the
    # customer about their allergies. `cake` is a Cake, and `taken_by` a Worker, or nil.
    class OrderFacts < Data.define(:phone, :allergies, :asked, :cake, :font, :notes, :label, :taken_by)
    end

    # A line of a bill: what it is for, and how many cents it adds or takes off.
    class Charge < Data.define(:reason, :cents)
    end

    # What an order costs, with a Charge for each line, what was paid, each a Payment, and what is owed, or less than nothing for
    # what there is to give back.
    class Bill < Data.define(:charges, :canceled, :price, :payments, :owed)
    end

    # What somebody fills in of an order: its `cake`, a CakeForm, the id of its `customer`, or nil for a new one, and the rest beside. `photo`
    # is whether it has one, `rush_percent` what a rush adds, and `discount` and `price` are in cents.
    class OrderForm < Data.define(:cake, :customer, :name, :phone, :allergy_free, :pickup, :notes, :photo, :rush, :rush_percent, :paid, :discount, :price)
    end

    # A draft of an order: its OrderForm, whether it is of a `new` order, whether somebody has `named` its customer, whether a photo is still
    # `coming`, whether they would lose something with it, the `cautions` of what they should know before they are done, and the one that the
    # cake has to be baked anew, or nil.
    class Draft < Data.define(:form, :new, :named, :coming, :changed, :cautions, :anew)
    end

    # Somebody who ordered before, to choose for another order, with how many they have ordered.
    class Regular < Data.define(:id, :name, :phone, :orders)
    end

    # The time of the pickup has passed.
    class GoneBy < Data.define(:pickup)
    end

    # Money that a customer paid, in cents, or less than nothing for what they got back. `taker` is the
    # Worker who took it, or nil where only the owner has worked.
    class Payment < Data.define(:taker, :cents)
    end

    # An order in a list. The `price` is in cents, and `stage` the name of that.
    class Order < Data.define(:id, :customer, :pickup, :stage, :canceled, :rush, :price, :paid, :look)
    end

    # A step into the orders of years: a `kind` of time, :year, :month, or :day, a day in it, and how many
    # orders there are.
    class DateStep < Data.define(:step, :kind, :date, :orders)
    end

    # An order at the end of these steps, with its id as the `step`.
    class DateOrder < Data.define(:step, :pickup, :customer)
    end

    # What there is at a place in the orders of years, each a DateStep or a DateOrder. `coming` is whether more of the bakery is on its
    # way.
    class Dates < Data.define(:lines, :may_change, :coming)
    end

    # The orders that somebody looks for in a `part` of the book, by their ids, since there can be those of years, and what they cost
    # together, in cents. `parts` has how many orders are in each, `sorts` what they can be sorted by, and `stages` the names of these.
    # `searching` is whether somebody looks for less than all of the part, `unopened` whether nobody has ever ordered, and `coming`
    # whether more of the bakery is on its way.
    class OrderBook < Data.define(:part, :parts, :found, :cents, :sorts, :stages, :searching, :unopened, :may_change, :coming)
    end

    # The same as somebody at the counter looks for one: each Order by its day, those to come first. `count` is how many there are in all
    # where these are only the first `most`, or nil, and `completing` the flavors that begin as somebody typed.
    class OrderSearch < Data.define(:part, :parts, :days, :count, :most, :today, :completing, :searching, :unopened, :may_change, :coming)
    end
  end
end
