# frozen_string_literal: true

require_relative "../../bakery/orders/input"
require_relative "../cakes/controller"
require_relative "../typing/typed"

module Bakery
  module Controllers
    # The orders that somebody looks for in the office: in a part of the book, by a text, and by rules.
    class OrderBook
      # `see` answers _SeesOrders.
      def initialize(see) = @see = see

      def look = @see.look
      # Somebody goes to a part of the book, and what they looked for counts there too.
      def look_in(part) = @see.look_for(part:)
      # Somebody typed a text.
      def look_for(text) = @see.look_for(text: text.strip)

      # Looks by a rule, or with nil by none. One is a `fact` of an order, a `test`, and a `value`, and :all or :any of some others is one
      # too: { any: [{ fact: "tiers", test: "at least", value: 3 }, { fact: "paid", test: "is", value: false }] }.
      def look_by(rule) = @see.look_by(rule && made(rule))
      def sort_by(name, descending: false) = @see.in_order_of(name, descending:)

      private

      def made(rule)
        parts = rule[:all] || rule[:any]
        return Input::OrderRule.new(fact: rule[:fact], test: rule[:test], value: rule[:value], parts: nil, holds: nil) unless parts

        Input::OrderRule.new(fact: nil, test: nil, value: nil, parts: parts.map { |part| made(part) }, holds: rule.key?(:all) ? :all : :any)
      end
    end

    # The orders that somebody looks for at the counter.
    class OrderSearch
      # `see` answers _SearchesOrders.
      def initialize(see) = @see = see

      def look = @see.look
      # Somebody looks in a part of the book, for a text, and for cakes with all of some flavors.
      def look_for(part, text, flavors) = @see.look_for(part:, text: text.strip, flavors:)
    end

    # The orders that customers come for next.
    class NextPickups
      # `see` answers _SeesNextPickups.
      def initialize(see) = @see = see
      def look(most) = @see.look(most)
    end

    # The orders of years, from a year to a month, to a day, and to an order.
    class Dates
      # `see` answers _SeesDates.
      def initialize(see) = @see = see
      # `path` has the steps that somebody took.
      def look(path = []) = @see.look(path)
    end

    # An order that somebody has before them, to read and to settle, whether anybody has taken it yet or not.
    class Settling
      # `see` answers _LooksAgain, `change` _ChangesOrder, and `settle` _SettlesOrder.
      def initialize(see, change, settle)
        @see = see
        @change = change
        @settle = settle
      end

      def look = @see.look
      # Takes an amount in dollars, or gives it `back`.
      def settle(dollars, back) = @settle.settle(cents(dollars), back:)
      def mark_as_paid(paid) = @change.change(paid:)

      private

      def cents(dollars) = (dollars * 100).round
    end

    # One that is in the book, which somebody can cancel, too.
    class Order < Settling
      # `edit` answers _EditsOrder, and `oven` _AnswersForCake.
      def initialize(see, edit, settle, oven)
        super(see, edit, settle)
        @edit = edit
        @oven = oven
      end

      # Cancels it, with another fee than the usual one, in dollars, where somebody says so, or changes the fee of a canceled one.
      def cancel(dollars = nil) = dollars ? @edit.cancel(fee: cents(dollars)) : @edit.cancel
      def reinstate = @edit.reinstate
      # Somebody said something of its cake in the oven, which is one of the answers that the view model has.
      def answer(said) = @oven.answer(@edit.id, said)
    end

    # Moving an order on to its next stage, with what has to be asked first.
    class MovingOn
      # `move` answers _MovesOrderOn.
      def initialize(move) = @move = move
      def advance = @move.advance
      # Somebody chose one of the choices, by its name there.
      def answer(said) = @move.answer(said)
    end

    # A person of the contacts who is on the way into an order. Leaving that at any time changes nothing.
    class ContactChoice
      # `choose` answers _ChoosesContact.
      def initialize(choose) = @choose = choose
      # `numbers` each have what they are called there.
      def take(name, numbers) = @choose.take(name, numbers)
      # Somebody chose one of the choices, by its place.
      def answer(place) = @choose.answer(place)
    end

    # An order that somebody fills in.
    class OrderForm < CakeForm
      # `see` answers _SeesCakeForm, and `fill` _FillsInOrder.
      def initialize(see, fill)
        super
        @fill_order = fill
      end

      def name(name) = @fill_order.change_customer(name: name.strip)
      def phone(phone) = @fill_order.change_customer(phone: phone.strip)
      # The customer or the name that somebody chose or typed where those are who ordered before.
      def enter_name(text) = @fill_order.name_customer(text.strip)
      def choose_customer(id) = @fill_order.choose_customer(id)
      def allergy_free(free) = @fill_order.say_allergy_free(free)

      def pickup(time) = @fill_order.change_order(pickup: time)
      def notes(notes) = @fill_order.change_order(notes:)
      def rush(rush) = @fill_order.change_order(rush:)
      def paid(paid) = @fill_order.change_order(paid:)
      # What the bakery takes off, and what a customer who canceled owes, in dollars, as somebody
      # types either. An empty text is nothing, and one that isn't a number leaves it as it is.
      def discount(text) = cents_in(text)&.then { |cents| @fill_order.set_discount(cents) }
      def fee(text) = cents_in(text)&.then { |cents| @fill_order.set_fee(cents) }

      # Brings a photo that somebody chose, by what the screen chose it with, and adds it once it is there, unless they stop that.
      def bring_photo(source) = @fill_order.bring_photo(source)
      def stop_photo = @fill_order.stop_photo
      def remove_photo
        @fill_order.stop_photo
        @fill_order.change_order(photo: nil)
      end

      private

      def cents_in(text) = text.strip.empty? ? 0 : Typed.number(text)&.then { |dollars| (dollars * 100).round }
    end

    # An order that the book has nothing of until somebody is done with it.
    class Draft < OrderForm
      # `write` answers _WritesDown.
      def initialize(see, fill, write)
        super(see, fill)
        @write = write
      end

      def write_down = @write.write_down
      # Calls the block after each change of it, also once a photo arrives.
      def watch(&) = @fill_order.watch(&)
    end
  end
end
