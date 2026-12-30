# frozen_string_literal: true

require_relative "../lib/main/core"

# Puts together what the tests need around the orders of a bakery, as Main does it. `records` are its Records.
module BakeryParts
  # Those of a bakery that nothing keeps, and that nobody has begun.
  def self.empty(book = nil, clock: -> { Time.now }) = Bakery::Records.new(book || Bakery::Book.new(clock:), photos: Bakery::NoPhotos.new, clock:)

  def self.beginning(records, history: nil) = Bakery::BeginBakery.new(ingredients: records.ingredients, flavors: records.flavors, orders: records.orders, acts: records.acts(history))
  def self.set_up(records, history:) = Bakery::SetUpShop.new(settings: records.settings, acts: records.acts(history))
  def self.sample(records, history:) = Bakery::DeleteSample.new(orders: records.orders, payments: records.payments, customers: records.customers, deliveries: records.deliveries, showpieces: records.showpieces, acts: records.acts(history))
  # A controller and a view model of how the bakery works.
  def self.settings(records, history:) = Bakery::Around.settings(set_up(records, history:), sample(records, history:))

  # `sharing` is a Sharing, or nil for an app that can't share.
  def self.share(records, sharing) = Bakery::ShareBakery.new(sharing, beginning: beginning(records), flavors: records.flavors, permission: records.staff)
  def self.keep_customers(records) = Bakery::KeepCustomers.new(customers: records.customers, orders: records.orders)
  def self.name_people(records) = Bakery::NamePeople.new(staff: records.staff, acts: records.acts)
  def self.work_together(records, share, membership) = Bakery::WorkTogether.new(staff: records.staff, settings: records.settings, names: name_people(records), share:, membership:)
  # What a House has a customer forgotten by, of a Folder, as a Keeper does it.
  Forgets = Data.define(:folder) do
    def forget(act, customer, orders) = folder.forget(act, [["customer", customer], *orders.map { |order| ["order", order] }])
  end

  # What a controller has a bakery know of a customer who is to be forgotten, by the id of an order of theirs.
  def self.forgetting(house, order)
    controller, shown = house.forgetting
    controller.look_at_order(order)
    shown
  end

  # What stands in the way of another order or showpiece, or nil.
  def self.missing(house, **)
    controller, shown = house.at_work
    controller.look_for_draft(**)
    shown.missing
  end

  def self.forget(records, keeper) = Bakery::ForgetCustomer.new(orders: records.orders, customers: records.customers, clock: records.clock, permission: records.staff, keeper:)
end
