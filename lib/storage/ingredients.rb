# frozen_string_literal: true

require_relative "../bakery/ingredient"
require_relative "of_a_kind"

module Bakery
  # The repository of what the bakery bakes with.
  class Ingredients
    include OfAKind

    # `deliveries` has how much of each came in.
    def initialize(book, work, deliveries)
      @book = book
      @work = work
      @deliveries = deliveries
    end

    def all = @all ||= ids.map { |id| read(id) }
    # The one of an id, or nil.
    def find(id) = all.find { |one| one.id == id }
    # The ids of those whose shelf somebody ever counted.
    def counted = @book.counted

    # Writes all of it but the count of its shelf, since whoever saves an ingredient has seen each other part, and what they
    # saw counts from then on.
    def save(ingredient) = @work.save(kind, ingredient.id, ingredient.with(correction: nil))
    # Writes only the count. To write the rest again would settle whatever two devices don't agree on there, which nobody
    # has looked at.
    def save_count(ingredient) = @work.save(kind, ingredient.id, { correction: ingredient.correction })

    # Something changed that can be about them.
    def renew = @all = nil

    private

    def kind = "ingredient"
    def read(id) = @book.ingredient(id, @deliveries.stock(id))
  end
end
