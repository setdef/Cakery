# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../cakes/looks_presenter"
require_relative "../common/view_models"
require_relative "../pantry/view_models"
require_relative "../words"
require_relative "view_models"

module Bakery
  module Presenters
    # Presents orders in lists. An order is the same thing in every list, and on every device.
    class OrderRowsPresenter
      # The orders by their ids. The block gives the Output::Order at a place, once its row shows.
      def rows(ids) = ViewModels::Rows.new(ids) { |at| row(yield(at)) }

      # An Output::Order.
      def row(order)
        look = order.look
        tiers, flavors, price = Words.tiers(look.tiers), look.flavors.join(" and "), Words.money(order.price)
        cake = "#{tiers}, #{flavors}"
        ViewModels::OrderRow.new(
          id: order.id, customer: order.customer, time: Words.time(order.pickup), pickup: Words.pickup(order.pickup), cake:, stage: order.canceled ? "Canceled" : order.stage, price:, paid: order.paid,
          summary: "#{Words.time(order.pickup)}#{', rush' if order.rush}#{', canceled' if order.canceled}\n#{cake}",
          as_text: "#{order.customer}: #{tiers} of #{flavors}, #{Words.pickup(order.pickup)}, #{price}", look: LooksPresenter.new.look(look)
        )
      end

      # An order that takes some of an ingredient, whose unit that is.
      def taker(order, amount, unit)
        amount = Words.amount(amount, unit)
        day = Words.day(order.pickup)
        ViewModels::TakerRow.new(**row(order).to_h, amount:, takes: "#{day}, takes #{amount}", in_words: "#{amount} for #{order.customer}, #{day}")
      end
    end
  end
end
