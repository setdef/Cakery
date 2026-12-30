# frozen_string_literal: true

require_relative "../bakery/customer"
require_relative "of_a_kind"

module Bakery
  # The repository of whoever has ordered here.
  class Customers
    include OfAKind

    # `bell` is the Bell that tells of each change.
    def initialize(book, work, bell)
      @book = book
      @work = work
      @bell = bell
    end

    # By name. Two of them can have one name.
    def all = @by_name ||= by_id.values.sort_by(&:name)
    # The one of an id, or nil.
    def find(id) = by_id[id]
    # Each by its id.
    attr_reader :by_id

    def ids = by_id.keys
    # What the bakery knows of one, also of one who is gone, whether they have a name, and whether they were forgotten.
    def known(id) = find(id) || @book.customer(id)
    def named?(id) = @book.named?(id)
    def forgotten?(id) = @book.forgotten?(id)
    # Those of a name, among thousands in the order of theirs.
    def called(name)
      first = all.bsearch_index { |customer| customer.name >= name } or return []
      all.drop(first).take_while { |customer| customer.name == name }
    end

    # Another number after each change to the bakery, for whoever remembers what they found.
    def version = @bell.version

    # Writes all of it, unlike Ingredients: whoever saves a customer has seen every part, and what they saw counts from then
    # on. That is how somebody settles what two devices don't agree on.
    def save(customer) = @work.save(kind, customer.id, customer)
    # Has some of the sample be the bakery's own from now on, by their ids. Nothing undoes that.
    def keep(act, ids) = @work.keep(act, ids.map { |id| [kind, id] })

    # Reads all of them, or only some anew, by their ids.
    def read_all
      @by_name = nil
      @by_id = @book.customers
    end

    def read(ids)
      @by_name = nil if ids.any?
      ids.each { |id| @book.here?(kind, id) ? by_id[id] = @book.customer(id) : by_id.delete(id) }
    end

    private

    def kind = "customer"
  end
end
