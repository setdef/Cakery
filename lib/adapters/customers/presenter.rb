# frozen_string_literal: true

require_relative "../../bakery/customers/output"
require_relative "../common/about_presenter"
require_relative "../common/nothing_presenter"
require_relative "../common/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::CustomersList. `row` is up to the presenter of each app, since a Mac has columns.
    class CustomersPresenter
      def initialize(shown) = @shown = shown

      # An Output::Customers. The block gives the Output::CustomerInList at a place, once its row shows.
      def customers(customers)
        @shown.rows = ViewModels::Rows.new(customers.found) { |at| row(yield(at)) }
        @shown.card = customers.selected&.then { |known| about(known) }
        @shown.nothing = (nothing(customers) if customers.found.empty?)
      end

      private

      def about(known)
        lines = known.orders.map { |order| "#{Words.day(order.pickup)}: #{Words.tiers(order.cake.tiers)}, #{Words.list(order.cake.flavors)}, #{Words.payment(order)}" }
        lines << "And #{known.before} before" if known.before.positive?
        AboutPresenter.new.about(known.name, known.phone, { "Allergies" => Words.list(known.allergies) }, { "Orders" => lines })
      end

      def nothing(customers) = NothingPresenter.of("No Customers Yet", "Whoever orders a cake is here from then on.", acts: %i[new_order], may_change: customers.may_change, coming: customers.coming)
    end
  end
end
