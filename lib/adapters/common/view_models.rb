# frozen_string_literal: true

module Bakery
  module ViewModels
    # What to tell somebody, as a title and a text. `help` is which page of the help is about it, by one
    # of SeeHelp::ABOUT, or nil.
    class Notice < Data.define(:title, :text, :help)
      def initialize(title:, text:, help: nil) = super
    end

    # What stands in the place of a list with nothing in it: a title, a text, and the acts that
    # somebody can choose there, each by one of ACTS. While it `waits`, more is on its way.
    class Nothing < Data.define(:title, :text, :acts, :waits)
      # What each act is called.
      ACTS = {
        new_order: "New Order", new_order_on_day: "New Order for This Day", set_up: "Set Up Your Bakery", end_search: "End Search", new_ingredient: "New Ingredient", new_flavor: "New Flavor", new_showpiece: "New Showpiece",
        put_back: "Put Back"
      }.freeze

      def initialize(title:, text: "", acts: [], waits: false) = super

      # The name of an act.
      def name(act) = ACTS.fetch(act)
    end

    # What stands beside a list about the thing that is selected there, in words: its title, a
    # note under that, texts by their captions, and lists of lines by their headings.
    class About < Data.define(:title, :note, :facts, :lists)
    end

    # An item of a menu: its title, the `act` that the view sends on, by its name there, and the key for
    # it, with the ones to hold: :command, :option, :shift, or :control.
    class Command < Data.define(:title, :act, :key, :holding)
      def initialize(title:, act:, key: "", holding: %i[command]) = super
    end

    # A menu, whose items are a Command each, another Menu, or nil for a line between two.
    class Menu < Data.define(:title, :items)
    end

    # A list that can have the orders of years. It has the ids of them all, and makes a row, by its place, once
    # somebody gets to see it.
    class Rows
      include Enumerable

      def initialize(ids, &make)
        @ids = ids
        @make = make
        @made = {}
      end

      def size = @ids.size
      def empty? = @ids.empty?
      def [](at) = (fetch(at) if (0...size).cover?(at))
      def fetch(at) = @made[at] ||= @make.call(at)
      def each(&) = size.times { |at| yield fetch(at) }
      # The place of one by its id, or nil.
      def place_of(id) = @ids.index(id)
    end

    # Names that somebody chooses some of, for a field to type them in, or a menu: `all` of them, those that are `chosen`, those that stand
    # in the field, the first text there that is none, or nil, and those that begin as somebody typed.
    class Names < Struct.new(:all, :chosen, :standing, :strange, :completing)
    end
  end
end
