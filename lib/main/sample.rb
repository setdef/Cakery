# frozen_string_literal: true

require_relative "../storage/folder"
require_relative "../bakery/opening/begin_bakery"

module Bakery
  # Orders, customers, and a pantry to look around with. The days count from the one
  # given, so the week is always this one.
  module Sample
    # How much of each ingredient came in.
    DELIVERED = { "flour" => 48, "almond-flour" => 7, "sugar" => 38, "cocoa" => 3, "walnuts" => 2.5, "butter" => 22, "eggs" => 190, "lemons" => 17, "carrots" => 6 }.freeze

    CREAM = Color.new(1.0, 0.96, 0.88)
    PINK = Color.new(0.98, 0.76, 0.82)
    MINT = Color.new(0.73, 0.91, 0.82)
    SKY = Color.new(0.69, 0.84, 0.95)
    COCOA = Color.new(0.45, 0.29, 0.21)
    BUTTER = Color.new(0.99, 0.89, 0.55)

    IMOGEN = Customer.new(id: "imogen", name: "Imogen Vale", phone: "555-0101")
    ODALYS = Customer.new(id: "odalys", name: "Odalys Finch", phone: "555-0103")

    # The orders, each with the days from today and the hour of its pickup.
    ORDERS = [
      [0, 10, { customer: Customer.new(name: "Percival Oakes", phone: "555-0104"), stage: Stage::READY, paid: true, cake: Cake.of("Carrot", icing: BUTTER, message: "Welcome Home") }],
      [0, 12, { customer: IMOGEN, stage: Stage::DECORATING, paid: true, cake: Cake.of("Vanilla", "Lemon", tiers: 2, icing: PINK, message: "Happy 7th, Wren!", piping: 3), notes: "Wren drew the cake that she would like.", photo: "wren.png" }],
      [0, 14, { customer: Customer.new(name: "Tobias Marsh", phone: "555-0102"), rush: true, cake: Cake.of("Chocolate", icing: COCOA, message: "Sorry I Forgot", font: "Marker Felt") }],
      [0, 16, { customer: ODALYS, paid: true, cake: Cake.of("Almond", "Vanilla", tiers: 3, icing: CREAM, message: "Odalys & Reed", piping: 4) }],
      [1, 11, { customer: Customer.new(name: "Marisol Quill", phone: "555-0105"), notes: "Leave room for a cardboard tassel on top.",
                cake: Cake.of("Vanilla", "Chocolate", tiers: 4, icing: SKY, message: "Class of the Year", font: "American Typewriter") }],
      [1, 13, { customer: IMOGEN, cake: Cake.of("Lemon", tiers: 3, icing: MINT, message: "Good Luck, Bea", piping: 2) }],
      [1, 15, { customer: Customer.new(name: "Lucian Thorn", phone: "555-0106", allergies: ["Wheat"]), paid: true, notes: "The Lemon tiers are for the guests. Lucian eats Almond.",
                cake: Cake.of("Almond", "Lemon", tiers: 5, icing: CREAM, message: "Lucian & Fern", piping: 5) }],
      [2, 12, { customer: Customer.new(name: "Beatrix Holloway", phone: "555-0107"), cake: Cake.new(tiers: 2, icing: PINK, message: "It's a Girl", shape: "Square") }],
      [2, 17, { customer: Customer.new(name: "Casper Dune", phone: "555-0108", allergies: ["Tree Nuts"]), cake: Cake.of("Chocolate", icing: SKY, message: "40 and Fine", font: "Marker Felt") }],
      [4, 11, { customer: ODALYS, paid: true, cake: Cake.of("Carrot", "Vanilla", tiers: 2, icing: BUTTER, message: "Thank You, Team", shape: "Square") }],
      [5, 13, { customer: Customer.new(name: "Willa Pemberton", phone: "555-0109"), cake: Cake.of("Chocolate", tiers: 3, icing: COCOA, message: "Fifty Years", piping: 3) }]
    ].freeze

    # Cakes that the bakery is proud of, for whoever wants one like them, each by its message.
    SHOWPIECES = [
      Cake.new(message: "Sweet Sixteen", tiers: 3, icing: PINK, piping: 4),
      Cake.of("Lemon", message: "Bon Voyage", tiers: 2, icing: SKY, font: "American Typewriter"),
      Cake.of("Lemon", message: "Garden Party", tiers: 2, icing: MINT, piping: 5),
      Cake.of("Chocolate", message: "Midnight Snack", icing: COCOA, piping: 0, font: "Marker Felt"),
      Cake.of("Almond", "Lemon", message: "Golden Hour", tiers: 4, icing: BUTTER, piping: 3),
      Cake.of("Almond", message: "First Snow", tiers: 5, icing: CREAM, piping: 5),
      Cake.new(message: "Square Deal", tiers: 2, icing: SKY, shape: "Square"),
      Cake.of("Carrot", message: "Harvest", tiers: 3, icing: BUTTER, piping: 2)
    ].freeze

    # The Records of a bakery with all of it, in a book that forgets it.
    def self.records(date = Date.today, clock: -> { Time.now })
      Records.new(Book.new(clock:), photos: NoPhotos.new, clock:).tap { |records| visit(records, date) }
    end

    # Puts all of it into the Records of a bakery that has yet to begin, marked so that DeleteSample can tell it
    # from what somebody enters.
    def self.visit(records, date = Date.today)
      BeginBakery.new(ingredients: records.ingredients, flavors: records.flavors, orders: records.orders, acts: records.acts).call
      records.write("Look Around", orders(records, date).merge(deliveries, ideas).transform_values { |written| { **Forms.of(written), "sample" => true } })
    end

    def self.orders(records, date)
      prices = records.settings.prices
      ORDERS.each_with_index.map do |(days, hour, parts), index|
        order = Order.new(id: "sample-#{index + 1}", number: index + 1, pickup: at(date + days, hour), prices:, **parts.except(:paid, :stage, :photo), photo: photo(records.photos, parts[:photo]))
        order = order.with(customer: order.customer.with(id: "customer-#{index}")) unless order.customer.id
        # Somebody has asked each of them, and has talked to those whose cake has what they are allergic to.
        order = order.settle until order.safe?
        order = order.with(work: order.work.bake(order.cake, OvenSetting::PHASES, order.pickup - (5 * 3600)).with(stage: parts[:stage])) if parts[:stage]
        payment = order.payment(records.payments.next_id, parts[:paid] ? order.price : 0, records.clock.now)
        { ["order", order.id] => Orders.whole(order), ["customer", order.customer.id] => order.customer, **(parts[:paid] ? { ["payment", payment.id] => payment } : {}) }
      end.reduce(:merge)
    end

    # Keeps one of the pictures beside this file. An app that was packaged without them has none.
    def self.photo(photos, name)
      path = File.join(__dir__.to_s, "sample", name.to_s)
      photos.put(File.binread(path)) if name && File.exist?(path)
    end

    def self.ideas = SHOWPIECES.each_with_index.to_h { |cake, index| [["idea", "sample-#{index + 1}"], Idea.new(id: "", name: cake.message, cake:)] }
    def self.deliveries = DELIVERED.to_h { |id, amount| [["delivery", "sample-#{id}"], { "here" => true, "ingredient" => id, "amount" => amount, "at" => 0 }] }

    def self.at(date, hour) = Time.new(date.year, date.month, date.day, hour)
  end
end
