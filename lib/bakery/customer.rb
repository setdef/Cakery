# frozen_string_literal: true

module Bakery
  # Who wants a cake, and what they are allergic to. Two people can have one name.
  Customer = Data.define(:id, :name, :phone, :allergies)

  class Customer
    def initialize(name:, id: nil, phone: "", allergies: []) = super
  end
end
