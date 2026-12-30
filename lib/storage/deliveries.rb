# frozen_string_literal: true

require_relative "../bakery/delivery"
require_relative "of_a_kind"
require_relative "tally"

module Bakery
  # The repository of what came in, and what was lost.
  class Deliveries
    include OfAKind

    def initialize(book, work)
      @book = book
      @work = work
    end

    # How much of an ingredient ever came in, by its id, and the ids of all that something came in of.
    def stock(ingredient) = @delivered[ingredient]
    def stocked = @delivered.keys
    # How much of that is of the sample.
    def of_sample(ingredient)
      came = 0
      @book.each_delivery { |_, one, amount, sample| came += amount if sample && one == ingredient }
      came
    end

    def save(delivery) = @work.save(kind, delivery.id, delivery)

    # Reads all of them, or only some anew, by their ids.
    def read_all = @delivered = Tally.new.tap { |tally| @book.each_delivery { |id, ingredient, amount| tally.count(id, ingredient, amount) } }
    def read(ids) = ids.each { |id| @book.delivery(id).then { |came| @delivered.count(id, came&.first, came&.last) } }

    private

    def kind = "delivery"
  end
end
