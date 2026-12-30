# frozen_string_literal: true

require_relative "../bakery/cake"
require_relative "of_a_kind"

module Bakery
  # The repository of the cakes that the bakery shows to whoever has yet to decide.
  class Showpieces
    include OfAKind

    # `flavors` has the recipe of each.
    def initialize(book, work, flavors)
      @book = book
      @work = work
      @flavors = flavors
    end

    # By name.
    def all = ids.filter_map { |id| find(id) }.sort_by { |idea| [idea.name.downcase, idea.id] }
    # The one of an id, or nil once nobody shows it any more.
    def find(id) = @book.idea(id) { |flavor| @flavors.known(flavor) }
    # Writes all of it, since whoever saves one has seen each part.
    def save(idea) = @work.save(kind, idea.id, idea)

    private

    def kind = "idea"
  end
end
