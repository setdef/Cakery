# frozen_string_literal: true

require_relative "../bakery/flavors"
require_relative "of_a_kind"

module Bakery
  # The repository of what the bakery bakes.
  class Flavors
    include OfAKind

    def initialize(book, work)
      @book = book
      @work = work
      @recipes = {}
    end

    def all = ids.map { |id| known(id) }
    # The one of an id, or nil once nobody bakes it any more.
    def find(id) = (known(id) if @book.here?(kind, id))
    # The same, also of one that nobody bakes any more.
    def known(id) = @recipes[id] ||= @book.flavor(id)

    # Writes all of it, since whoever saves one has seen each part.
    def save(flavor) = @work.save(kind, flavor.id, flavor)

    # Lets go of all that was read.
    def renew = @recipes = {}

    # Notes the recipes that changed, or whose ingredients did, by the ids of these. Returns whether any is another one now.
    def read(flavors, ingredients)
      noted = @recipes.select { |id, flavor| flavors.include?(id) || ingredients.any? { |one| flavor.takes.key?(one) } }
      noted.each_key { |id| @recipes.delete(id) }
      # Each is read before anybody asks, so that whoever does gets the same one every time.
      noted.reject { |id, before| known(id) == before }.any?
    end

    private

    def kind = "flavor"
  end
end
