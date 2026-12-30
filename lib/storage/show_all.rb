# frozen_string_literal: true

require_relative "../bakery/diary"
require_relative "../bakery/order"

module Bakery
  # Asks for whatever a screen can, and so raises when there is something that this version of the app
  # can't show. With years of orders, all of it takes a fifth of a second. Each thing is asked
  # by itself for what others need of it: a change can come before the order that it matters to, and
  # would keep the bakery from opening once that is there.
  class ShowAll
    # `records` are the Records of the bakery.
    def initialize(records) = @records = records

    # With some `things`, by the kind and the id of each, only those of the customers, the orders, and the ideas count.
    def call(things = nil)
      show_the_bakery
      show_the_pantry
      @records.flavors.all.each { |flavor| as_texts([flavor.name], flavor.contains, flavor.method) && show_order(Cake.new(recipes: [flavor])) }
      those(things, "customer", @records.customers).each { |customer| as_texts([customer.name, customer.phone], customer.allergies) && show_order(Cake.new, customer:) }
      those(things, "order", @records.orders).each { |order| ask(order) }
      those(things, "idea", @records.showpieces).each { |idea| show_order(idea.cake) }
    end

    private

    # Those of a kind that there are, or that are among the things.
    def those(things, kind, repository) = (things ? things.filter_map { |one, id| id if one == kind }.uniq : repository.ids).filter_map { |id| repository.find(id) }

    def show_the_bakery
      settings = @records.settings
      today = Diary.new(@records.orders.schedule, settings.working_day).day(@records.clock.today)
      show_order(Cake.new)
      [settings.working_day.hours.each_value { |hours| hours + 1 }, today.tasks, today.tight_at, settings.name.strip, settings.calendar, @records.staff.people]
      oven = Oven.at(@records.clock.now, settings.oven, @records.orders.unfinished)
      [oven.phases.sum(&:minutes), oven.full?]
    end

    def show_the_pantry
      pantry = @records.shelves.pantry
      pantry.low
      pantry.ingredients.each do |one|
        as_texts([one.name, one.unit, one.room.round(2).to_s], one.place, one.contains || [], one.packages.map { |package| package.count(1) + package.holds.round(2).to_s })
      end
    end

    # Lists of texts. A single text, and a hash, can't be joined.
    def as_texts(*lists) = lists.each { |texts| texts.join && texts.each(&:strip) }
    # An order that nobody has taken, for a cake, or of a customer.
    def show_order(cake, customer: Customer.new(name: "", allergies: %w[Milk])) = ask(Order.new(customer:, cake:, pickup: @records.clock.now, prices: @records.settings.prices))
    def ask(order) = [order.number + 1, order.pickup, order.bill.charges, order.takes.each_value.sum, order.dangers, order.doubts, order.unsettled, order.allergies.join, order.words, order.cake.icing.to_s, order.cake.font.strip]
  end
end
