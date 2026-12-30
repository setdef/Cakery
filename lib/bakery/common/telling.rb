# frozen_string_literal: true

require_relative "../pickups/output"
require_relative "../order"
require_relative "../cakes/output"
require_relative "../orders/output"
require_relative "../customers/output"
require_relative "../staff/output"

module Bakery
  # Makes Output of what the bakery has, for the use cases.
  module Telling
    # How long a pickup is in a calendar, in seconds.
    LASTS = 30 * 60

    def self.cake(cake) = Output::Cake.new(tiers: cake.tiers, shape: cake.shape, odd_sizes: cake.odd_sizes, flavors: cake.flavors, message: cake.message, contains: cake.contains, unsaid: cake.unsaid)
    def self.to_find(order) = order.cake.then { |cake| Output::ToFind.new(label: order.label.to_s, tiers: cake.tiers, shape: cake.shape, odd_sizes: cake.odd_sizes, flavors: cake.flavors) }
    def self.pickup(order) = Output::Pickup.new(order.id, to_find(order), order.pickup, order.pickup + LASTS)
    def self.tint(color) = Output::Tint.new(color.red.clamp(0.0, 1.0), color.green.clamp(0.0, 1.0), color.blue.clamp(0.0, 1.0), color.dark?)

    def self.pieces(lettering)
      lettering.pieces.map { |piece| piece.look.then { |look| Output::Piece.new(piece.words, look.color&.then { |color| tint(color) }, look.size, look.bold?, look.italic?, look.underline?) } }
    end

    def self.look(cake)
      Output::Look.new(tiers: cake.tiers, tier_inches: cake.tier_inches, round: cake.round?, shape: cake.shape, flavors: cake.flavors, icing: tint(cake.icing), piping: cake.piping, message: cake.message, font: cake.font, pieces: pieces(cake.lettering))
    end

    def self.order(order)
      Output::Order.new(id: order.id, customer: order.customer.name, pickup: order.pickup, stage: order.stage.name, canceled: order.canceled, rush: order.rush, price: order.price, paid: order.paid, look: look(order.cake))
    end

    # Gives the Output::Order at a place among some, for whoever presents them in rows, which can be those of years. Each is made
    # once its row shows.
    def self.at(orders) = ->(at) { order(orders.fetch(at)) }

    def self.worker(person) = Output::Worker.new(person.name, person.here, person.owner)
    def self.past(order) = Output::PastOrder.new(pickup: order.pickup, cake: cake(order.cake), price: order.price, received: order.received, owed: order.owed)
  end
end
