# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../cakes/form_presenter"
require_relative "../typing/typed"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::OrderForm, what somebody fills in of an order.
    class OrderFormPresenter < CakeFormPresenter
      # An Output::OrderForm.
      def order_form(form)
        cake(form.cake)
        @shown.customer = form.customer
        @shown.name = form.name
        @shown.phone = form.phone
        @shown.allergy_free = form.allergy_free
        @shown.pickup = form.pickup
        @shown.notes = form.notes
        @shown.photo = form.photo
        @shown.rush = form.rush
        @shown.rush_in_words = "Rush order, #{form.rush_percent}% more"
        @shown.paid = form.paid
        @shown.discount = Typed.write(form.discount / 100.0)
        @shown.fee = Typed.write(form.price / 100.0)
      end
    end
  end
end
