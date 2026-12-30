# frozen_string_literal: true

require_relative "fill_in_order"
require_relative "output"
require_relative "../cakes/see_cake_form"

module Bakery
  # Somebody looks at what they fill in of an order in the book.
  class SeeOrderForm < SeeCakeForm
    def look = @output.order_form(form)

    private

    # Who it is for, when, and what it costs, with its cake.
    def form
      order = @fill.order
      Output::OrderForm.new(cake:, customer: order.customer.id, name: order.customer.name, phone: order.customer.phone, allergy_free: @fill.allergy_free?, pickup: order.pickup, notes: order.notes, photo: !order.photo.nil?,
                            rush: order.rush, rush_percent: order.prices.rush, paid: order.paid, discount: order.discount, price: order.price)
    end
  end
end
