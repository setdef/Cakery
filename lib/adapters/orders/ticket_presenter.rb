# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../cakes/looks_presenter"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Ticket, what the kitchen has beside the cake.
    class TicketPresenter
      def initialize(shown) = @shown = shown

      # An Output::Order and an Output::OrderFacts.
      def ticket(order, facts)
        lines = lines(order, facts)
        @shown.title = "Order #{facts.label}"
        @shown.lines = lines
        @shown.text = ViewModels::PrintedLine.text(lines)
      end

      private

      def lines(order, facts)
        cake = facts.cake
        before = { "Pickup" => Words.pickup(order.pickup), "Phone" => facts.phone, "Cake" => "#{Words.size(cake)}, #{cake.flavors.join(' and ')}" }
        after = { "Contains" => Words.contents(cake.contains, cake.unsaid), "Allergies" => Words.allergies(facts.allergies, facts.asked), "Notes" => facts.notes, "Price" => "#{Words.money(order.price)}#{', paid' if order.paid}" }
        told, more = [before, after].map { |parts| Words.filled(parts).map { |name, text| ViewModels::PrintedLine.new("#{name}: #{text}") } } #: [Array[ViewModels::PrintedLine], Array[ViewModels::PrintedLine]]
        look = LooksPresenter.new.look(order.look)
        [ViewModels::PrintedLine.new("Order #{facts.label}: #{order.customer}"), ViewModels::PrintedLine.new(""), *told, *ViewModels::PrintedLine.of_message("Message: ", look), *more]
      end
    end
  end
end
