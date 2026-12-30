# frozen_string_literal: true

module Bakery
  module Output
    # An order of a customer's, and what it cost, what was paid, and what is owed, in cents.
    class PastOrder < Data.define(:pickup, :cake, :price, :received, :owed)
    end

    # A customer, with the latest of their orders, and how many came before these.
    class KnownCustomer < Data.define(:name, :phone, :allergies, :orders, :before)
    end

    # A customer in a list, with the number of their orders, and the time of the last pickup, or nil.
    class CustomerInList < Data.define(:id, :name, :phone, :allergies, :orders, :latest)
    end

    # What somebody puts right of a customer, as far as they got, whether it can be written down, and whether they would lose
    # something with it.
    class CustomerForm < Data.define(:name, :phone, :allergies, :complete, :changed)
    end

    # What to ask about a person of the contacts, by its `kind`. `name` is what the contacts call them.
    #
    # - :which_number has the `choices`, each what a number is called there, and the number.
    # - :same has the one customer who may be the same person, by name and number.
    # - :which has several of these.
    # - :replace has `changes`, each :name or :phone, what is there, and what would take its place.
    #
    # The answer to :same and :which can also be the place after the last choice, for somebody else. That
    # to :replace is 0, or 1 to keep what is there.
    class ContactQuestion < Data.define(:kind, :name, :choices, :changes)
      def initialize(kind:, name:, choices: [], changes: []) = super
    end

    # A customer whom somebody is about to have forgotten, by their id: what they are called, whether it is possible for whoever has this device,
    # and the time of the next pickup that they still come for, or nil.
    class Forgetting < Data.define(:customer, :name, :possible, :pickup)
    end

    # Those of the customers whom somebody looks for, by their ids, since there are thousands, and the KnownCustomer whom they selected, or
    # nil. `coming` is whether more of the bakery is on its way.
    class Customers < Data.define(:found, :selected, :may_change, :coming)
    end
  end
end
