# frozen_string_literal: true

module Bakery
  # What the use cases give to whoever presents it: plain values, with no words for a screen, and
  # nothing of the bakery that somebody could change.
  module Output
    # Why something can't be written down yet, by its `kind`, and the name of what it is `about`, or an
    # empty one: :nameless; :name_taken; :no_ingredient, for a line that says none; :no_amount;
    # :no_room; :no_package, for one without a word or an amount; or :unread, for a text that is no number.
    class Trouble < Data.define(:kind, :about)
      def initialize(kind:, about: "") = super
    end

    # Why something wasn't possible, by its `kind`, and the detail of it, as Explained has them. Beside the reasons of those errors, a `kind`
    # can be :system, with what the system said, or :fault, after what nobody foresaw.
    class Reason < Data.define(:kind, :detail)
      def initialize(kind:, detail: nil) = super
    end

    # Names that somebody chooses some of: `all` that there are, those that are `chosen`, those that stand in a field, as far as they are
    # names, the first text there that is none, or nil, and those that begin as somebody typed.
    class Names < Data.define(:all, :chosen, :standing, :strange, :completing)
    end
  end
end
