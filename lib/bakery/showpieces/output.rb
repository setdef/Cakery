# frozen_string_literal: true

module Bakery
  module Output
    # A cake to show, and what it would cost today, in cents.
    class Idea < Data.define(:name, :cake, :price)
    end

    # A cake to show, in a list, with its Look.
    class IdeaInList < Data.define(:id, :name, :cake, :look)
    end

    # What somebody fills in of a cake to show: its CakeForm, whether it is `new`, its name, whether they would lose something
    # with it, and a Trouble that keeps it from being written down, or nil.
    class ShowpieceForm < Data.define(:cake, :new, :name, :changed, :trouble)
    end

    # The cakes that show, each an IdeaInList, and the Idea that somebody selected, or nil. `coming` is whether more of the bakery is on
    # its way.
    class Showpieces < Data.define(:all, :selected, :may_change, :coming)
    end
  end
end
