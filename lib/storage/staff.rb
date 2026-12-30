# frozen_string_literal: true

require_relative "../bakery/people"

module Bakery
  # The repository of whoever works at the bakery. It also has what whoever is at this device may do.
  class Staff
    def initialize(book, work)
      @book = book
      @work = work
    end

    def people = @people ||= People.new(@book.names, @book.by, @book.active)
    # The Person who wrote what a field of a thing has, by the kind and the id of that, such as who took an order down for `here`.
    def writer(kind, id, field = "here") = people[@book.writer(kind, id, field)]
    # Whether whoever has this device may change the bakery, or only look at it.
    def may_change? = @book.may_change

    # Writes what somebody is called, by their id.
    def rename(id, name) = @work.save("person", id, { here: true, name: })

    # Something changed that can be about them.
    def renew = @people = nil
  end
end
