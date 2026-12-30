# frozen_string_literal: true

require_relative "../orders/view_models"

module Bakery
  module ViewModels
    # A shelf in the table of a Mac, with a text for each column. `level` is how full it is after the orders, from 0
    # to 1, which `fullness` says in words. Below `low_at` it is low, and below `nothing_at` it has next to nothing.
    class ShelfRow < Data.define(:id, :name, :place, :on_shelf, :left, :low, :level, :low_at, :nothing_at, :fullness)
    end

    # A shelf in the list of an iPhone or iPad, which has no room for columns, so one text has the amounts.
    class ShelfCell < Data.define(:id, :name, :place, :amounts, :low)
    end

    # A Mac's pantry. `title`, `table`, `columns`, `buttons`, `nothing_selected`, `card_buttons`, and `runs_low` are the names on it: its
    # title, what VoiceOver calls the table, the titles of the columns by their names, the buttons over it, what stands beside it with
    # no shelf selected, the buttons there, and what the sign for a low shelf says. `shelves` has a ShelfRow for each, `nothing` is what
    # to say in the place of none, or nil, and `card` the About of the selected one, or nil. A button or a menu item whose act isn't
    # among those that are `on` is gray.
    class PantryRoom < Struct.new(:title, :table, :columns, :buttons, :nothing_selected, :card_buttons, :runs_low, :shelves, :nothing, :card, :on)
    end

    # The pantry of an iPhone or iPad: a ShelfCell for each shelf, the same by the titles of their sections, and what to say in the
    # place of none, or nil.
    class PantryList < Struct.new(:shelves, :sections, :nothing)
    end

    # How many shelves run low, as a number beside the name of a room, and that in words.
    class LowShelves < Struct.new(:count, :words)
    end

    # One shelf: its name, or nil once it is gone, the About of it, a TakerRow for each order that takes from it, and what to say in
    # the place of none, or nil.
    class ShelfPage < Struct.new(:name, :about, :takers, :nothing)
    end

    # A number beside the name of a room, and that in words.
    class Badge < Data.define(:count, :words)
    end

    # A form for a shelf: its title, what can have happened, with the place of what did, a ShelfField for each number,
    # what the shelf has now, and after this, what the button says that writes it down, whether it can, and
    # whether somebody would lose something with the form.
    class ShelfForm < Struct.new(:title, :ways, :way, :fields, :summary, :done, :complete, :begun)
    end

    # A form for an ingredient: whether it is `new`, its title, what the button says that writes it down, what is in it, as texts, with the
    # names of what people can be allergic to in it, and a PackageLine for each package, why it can't be written down yet, or nil, and whether
    # it can be taken off the shelves. `refusal` is why the package that somebody added last is no good, or nil, and `written` the id of the
    # ingredient once it is written down.
    class IngredientForm < Struct.new(:new, :title, :done, :name, :unit, :place, :room, :contains, :harmless, :packages, :trouble, :droppable, :refusal, :written)
    end

    # What an ingredient comes in, as texts.
    class PackageLine < Data.define(:one, :several, :holds)
    end

    # What to enter. `whole` is for a number that counts packages, such as bags, and `unit` for any other.
    class ShelfField < Data.define(:title, :whole, :unit)
    end

    # An order that takes from a shelf, with how much. `takes` has the day of pickup too, for a list whose rows have the
    # customer and the time, and no heading for the day, and `in_words` all of it in one line.
    class TakerRow < Data.define(*OrderRow.members, :amount, :takes, :in_words)
      def paid? = paid
    end
  end
end
