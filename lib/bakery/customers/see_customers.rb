# frozen_string_literal: true

require_relative "know_customers"
require_relative "output"

module Bakery
  # Somebody looks up who has ordered here.
  class SeeCustomers
    # `known` is a KnowCustomers. `permission` answers `may_change?`, `coming` says whether more of the bakery is on its way from
    # another device, and `output` answers _CustomersOutput.
    def initialize(known:, permission:, coming:, output:)
      @known = known
      @permission = permission
      @coming = coming
      @output = output
    end

    # Tells `output` of all of them, or of those whose name, phone, or allergies have what somebody `typed`, and more of the one whom they
    # `selected`, by the id. Its block gives the Output::CustomerInList at a place, once the row shows.
    def look(typed = "", selected = nil)
      found = @known.matching(typed)
      @output.customers(Output::Customers.new(found: found.map(&:id), selected: selected && @known.told(selected), may_change: @permission.may_change?, coming: @coming.call)) do |at|
        known = found.fetch(at)
        known.customer.then { |one| Output::CustomerInList.new(known.id, one.name, one.phone, one.allergies, known.orders, known.latest) }
      end
    end
  end
end
