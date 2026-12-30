# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"
require_relative "../customer"

module Bakery
  # Finds those who have ordered here, for whoever looks one up, or takes another order of theirs.
  class KnowCustomers
    # A customer with the number of their orders, and the one that they come for last, or nil.
    # Canceled orders don't count.
    Known = Data.define(:customer, :orders, :last)

    class Known
      def id = customer.id
      # The time of that pickup. There are thousands of customers, and few of them show at once.
      def latest = last&.pickup
    end

    # `customers` is the repository of these, and `orders` that of what they ordered.
    def initialize(customers:, orders:)
      @customers = customers
      @orders = orders
    end

    # By name. A sheet asks again at each letter that somebody types, so it looks again only after a change.
    def all
      @all = nil unless @version == @customers.version
      @version = @customers.version
      @all ||= look
    end

    # All, or those whose name, phone, or allergies have what somebody typed. A phone can be typed
    # without its dashes.
    def matching(text)
      typed = text.strip.downcase
      return all if typed.empty?

      digits = typed.delete("^0-9")
      all.select do |known|
        one = known.customer
        [one.name, one.phone, *one.allergies].any? { |words| words.downcase.include?(typed) } || (!digits.empty? && typed.match?(/\A[\d\s()+.-]+\z/) && one.phone.delete("^0-9").include?(digits))
      end
    end

    # A customer by their id, or nil.
    def find(id) = all.find { |known| known.id == id }&.customer

    # The orders of a customer, with the latest first.
    def orders(id) = @orders.all.select { |order| order.customer.id == id }.reverse

    # Each by a label with their phone, which tells two of one name apart. Every form of an order
    # offers them, and there are thousands.
    def by_label
      customers = @customers.all
      @by_label = nil unless @labeled.equal?(customers)
      @labeled = customers
      @by_label ||= customers.to_h { |customer| [[customer.name, customer.phone].reject(&:empty?).join(", "), customer] }
    end

    # Those whose name has what somebody typed, other than the one of an id, as many as fit.
    def fitting(name, except: nil, most: 8)
      typed = name.strip.downcase
      typed.empty? ? [] : all.select { |known| known.id != except && known.customer.name.downcase.include?(typed) }.first(most)
    end

    # So many of a customer's latest orders are told of at once.
    MOST = 12

    # What the bakery knows of one, an Output::KnownCustomer, or nil once they are gone.
    def told(id)
      customer = find(id) or return
      orders = orders(id)
      Output::KnownCustomer.new(name: customer.name, phone: customer.phone, allergies: customer.allergies, orders: orders.first(MOST).map { |order| Telling.past(order) }, before: [orders.size - MOST, 0].max)
    end

    private

    def look
      orders = @orders.all.group_by { |order| order.customer.id }
      @customers.all.map { |customer| orders.fetch(customer.id, []).then { |theirs| Known.new(customer, theirs.size, theirs.last) } }
    end
  end
end
