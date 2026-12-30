# frozen_string_literal: true

require_relative "take_contact"

module Bakery
  # Somebody takes a person of their contacts into an order, and answers what there is to ask about them.
  class ChooseContact
    # `fill` is a FillInOrder, and `output` answers _ContactOutput.
    def initialize(fill, output)
      @fill = fill
      @output = output
    end

    # `name` is what the contacts call them, and `numbers` has each of theirs with what it is called there. Tells `output` what to ask, or
    # that nothing is left to do.
    def take(name, numbers)
      @taking = @fill.take_contact(name, numbers)
      ask
    end

    # Takes one of the choices of the question, by its place.
    def answer(place)
      @taking&.answer(place)
      ask
    end

    private

    def ask = @taking&.question.then { |asked| asked ? @output.contact(asked) : @output.gone }
  end
end
