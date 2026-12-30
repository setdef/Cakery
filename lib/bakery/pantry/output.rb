# frozen_string_literal: true

module Bakery
  module Output
    # A shelf: its ingredient, by id and name, the `unit` that its amounts count, where it is, part by
    # part, how much is on it, and how much the orders leave, which is less than nothing where they need
    # more than there is. `level` is how full it is after the orders, from 0 to 1, and `low` whether
    # somebody has to buy more. Below `low_at` it is low, and below `nothing_at` it has next to nothing.
    class Shelf < Data.define(:id, :name, :unit, :place, :on_shelf, :left, :level, :low, :low_at, :nothing_at)
    end

    # What an ingredient comes in: a word for several, and how much one holds.
    class Package < Data.define(:several, :holds)
    end

    # An order with a cake to bake that takes some of an ingredient, and how much.
    class Taker < Data.define(:order, :amount)
    end

    # What somebody asks of a shelf: beside that, how much there is `room` for, the `packages` that it comes
    # in, what somebody can be allergic to in it, or nil while nobody has said, and the Takers.
    class ShelfTold < Data.define(:shelf, :room, :packages, :contains, :takers)
    end

    # What somebody fills in for a shelf, as far as they got. `way` is one of FillInShelf::WAYS. The amounts are
    # what the shelf has `before`, and `after` this. `complete` is whether it can be written down,
    # and `unread` a text that somebody typed for a number, or nil.
    class ShelfEntry < Data.define(:name, :unit, :packages, :way, :before, :after, :begun, :complete, :unread)
    end

    # What an ingredient comes in, as somebody fills that in: a word for one, a word for several, and how much one holds, or nil,
    # with the text that they typed for it where that is no number.
    class PackageLine < Data.define(:one, :several, :holds, :unread)
    end

    # What somebody fills in of an ingredient, as far as they got: whether it is `new`, its parts, with the text for the `room`
    # that is no number, or nil, the PackageLines, a Trouble that keeps it from being written down, or nil, and whether it can
    # be taken off the shelves.
    class IngredientForm < Data.define(:new, :name, :unit, :place, :room, :room_unread, :contains, :harmless, :packages, :trouble, :droppable)
    end

    # The pantry: every Shelf, the same by where they are, with those that run `low` under nil, how many these are, the ShelfTold of the
    # one that somebody selected, or nil, whether that can be dropped, since no flavor takes it, whether whoever has this device may
    # change the bakery, and whether more of it is on its way.
    class Pantry < Data.define(:shelves, :places, :low, :selected, :droppable, :may_change, :coming)
    end
  end
end
