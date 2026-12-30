# frozen_string_literal: true

require_relative "../cakes/controller"

module Bakery
  module Controllers
    # The cakes that the bakery shows to whoever has yet to decide. What a screen has selected comes along by its id, or nil.
    class Showpieces
      # `see` answers _SeesSelected, and `stop` _DropsShowpieces.
      def initialize(see, stop)
        @see = see
        @stop = stop
      end

      def look(selected = nil) = @see.look(selected)
      def drop(id) = @stop.drop(id)
    end

    # A cake to show that somebody fills in.
    class ShowpieceForm < CakeForm
      # `see` answers _SeesCakeForm, `fill` _FillsInCake, `draft` _NamesShowpiece, and `write` _WritesDown.
      def initialize(see, fill, draft, write)
        super(see, fill)
        @draft = draft
        @write = write
      end

      def name(name)
        @draft.name = name
      end

      def write_down = @write.write_down
    end
  end
end
