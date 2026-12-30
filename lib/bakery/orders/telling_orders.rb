# frozen_string_literal: true

require_relative "output"
require_relative "../cakes/output"
require_relative "../common/telling"

module Bakery
  # Makes Output of an order that somebody has before them. `edit` is a LookUpOrder, or a DraftOrder until somebody takes the order.
  module TellingOrders
    # How it stands. `answers` is an AnswerForCake.
    def self.now(edit, answers)
      order = edit.order
      Output::OrderNow.new(order: Telling.order(order), label: order.label.to_s, taken: !order.id.nil?, may_change: edit.may_change?, act: order.stage.act, hindrance: edit.hindrance,
                           price: order.price, received: order.received, owed: order.owed, payable: edit.payable?, answers: order.id ? answers.to(order.id) : [])
    end

    def self.facts(edit)
      order = edit.order
      Output::OrderFacts.new(phone: order.customer.phone, allergies: order.allergies, asked: order.asked?, cake: Telling.cake(order.cake), font: order.cake.font, notes: order.notes, label: order.label.to_s, taken_by: edit.taken_by)
    end

    # What it costs, what was paid, and what is left. A canceled order costs its fee.
    def self.bill(edit)
      order = edit.order
      charges = order.canceled ? [] : order.bill.charges.map { |charge| Output::Charge.new(charge.reason, charge.cents) } #: Array[Output::Charge]
      Output::Bill.new(charges:, canceled: order.canceled, price: order.price, payments: edit.payments, owed: order.owed)
    end
  end
end
