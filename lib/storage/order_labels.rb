# frozen_string_literal: true

module Bakery
  # Two devices can give out one number. The orders after the first get a letter, by their
  # ids, so that every device has the same letter for each. Those of the sample come last,
  # since no other device has them.
  class OrderLabels
    # `book` answers `number` and `sample?`, and `numbers` has that of each order, by its id.
    def initialize(book, numbers)
      @book = book
      @ids = numbers.keys.group_by { |id| numbers.fetch(id) }.transform_values { |ids| in_turn(ids) }
    end

    def of(id, number)
      place = @ids.fetch(number).index(id) || 0
      place.zero? ? number.to_s : "#{number}#{('A'..).first(place + 1).last}"
    end

    # The ids of the orders whose labels an order can change, itself among them.
    def namesakes(id)
      number = @book.number(id)
      @ids[number] = in_turn([*@ids[number], id].uniq)
    end

    private

    def in_turn(ids) = ids.one? ? ids : ids.sort_by { |id| [@book.sample?("order", id) ? 1 : 0, id] }
  end
end
