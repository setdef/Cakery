# frozen_string_literal: true

require_relative "../stage"
require_relative "input"
require_relative "../common/name_list"
require_relative "rule"

module Bakery
  # Somebody looks for orders: in a part of the book, by a text, and by a rule.
  class FindOrders
    # The parts of the book, each with the orders in it, on a day.
    PARTS = {
      "Today" => ->(orders, today) { orders.schedule.on(today) },
      "This Week" => ->(orders, today) { (today..today + 6).flat_map { |date| orders.schedule.on(date) } },
      # Somebody who canceled can owe for the work, or have money to get back.
      "Unpaid" => ->(orders, _) { orders.unsettled },
      "All Orders" => ->(orders, _) { orders.all },
      "Canceled" => ->(orders, _) { orders.canceled }
    }.freeze
    # What the orders can be sorted by.
    SORTS = {
      "customer" => ->(order) { order.customer.name }, "pickup" => :clock.to_proc, "cake" => ->(order) { order.cake.tiers },
      "price" => :price.to_proc, "stage" => ->(order) { order.stage.place }
    }.freeze

    # A text that is in the customer's name, the message, or a flavor, or that is an order's
    # number.
    attr_reader :text
    # A Rule that the orders fit, or nil.
    attr_reader :rule
    # The names of flavors that the cake has to have, all of them.
    attr_reader :flavors
    attr_reader :part

    # `orders` and `flavors` are the repositories. `clock` answers `today`, and `permission` answers `may_change?`.
    def initialize(orders:, flavors:, clock:, permission:, part: "This Week")
      @orders = orders
      @flavor_book = flavors
      @clock = clock
      @permission = permission
      @text = @typed = ""
      @flavors = []
      self.part = part
      in_order_of("pickup")
    end

    def may_change? = @permission.may_change?

    def part=(name)
      PARTS.fetch(name)
      @part = name
      @found = nil
    end

    def text=(text)
      @text = text
      @typed = text.downcase
      @number = @typed.delete_prefix("order ").delete_prefix("#")
      @digits = Integer(@number, 10, exception: false)
      @found = nil
    end

    def rule=(rule)
      @rule = rule
      @found = nil
    end

    def flavors=(flavors)
      @flavors = flavors
      @found = nil
    end

    # Looks in another part, for another text, or for other flavors, and otherwise for the same as before.
    def look_for(part: self.part, text: self.text, flavors: self.flavors)
      self.part = part
      self.text = text
      self.flavors = flavors
    end

    def in_order_of(name, descending: false)
      @sort = SORTS.fetch(name)
      @descending = descending
      @found = nil
    end

    # Several parts of a screen ask for the same ones, so it looks again only after a change.
    def orders
      @found = nil unless @version == @orders.version
      @version = @orders.version
      @found ||= look
    end

    # The orders as somebody at the counter looks for one: those of today and later by
    # pickup, then those before, from the latest back. Returns at most `limit` of them, for
    # a screen that would be slow with years of orders, and how many there are in all.
    def upcoming_first(limit)
      found = orders
      ahead, before = split(found)
      ahead = ahead.first(limit)
      [ahead + before.last(limit - ahead.size).reverse, found.size]
    end

    # The same by date, and how many there are in all when that is more than `limit`, or nil.
    def by_day(limit)
      found, count = upcoming_first(limit)
      [found.group_by(&:date), (count if count > found.size)]
    end

    # Looks by an Input::OrderRule, or with nil by none.
    def look_by(rule)
      self.rule = rule && made(rule)
    end

    # What they cost together, in cents.
    def cents = orders.sum(&:price)
    def today = @clock.today
    # Whether somebody looks for less than all of a part, and whether nobody has ever ordered.
    def searching? = !rule.nil? || !text.empty? || flavors.any?
    def unopened? = @orders.empty?
    # The flavors that begin as somebody typed, without those that they chose.
    def completing = text.empty? ? [] : NameList.flavors(@flavor_book) { [] }.completing(text) - flavors
    def stages = Stage::ALL.map(&:name)
    # The parts of the book, and what orders can be sorted by.
    def parts = PARTS.keys
    def sorts = SORTS.keys

    # How many orders are in each part, counted anew only after a change or on another day.
    def counts
      now = [@orders.version, today]
      @counts = nil unless @counted == now
      @counted = now
      @counts ||= parts.to_h { |part| [part, in_part(part).size] }
    end

    private

    def made(rule)
      parts = rule.parts&.map { |part| made(part) } or return Rule.on(rule.fact.to_s, rule.test.to_s, rule.value)
      rule.holds == :all ? Rule.all(parts) : Rule.any(parts)
    end

    # The orders of today and later, and those before. Orders by their pickup, as those of ten
    # years are, needn't be looked at one by one.
    def split(found)
      today = self.today
      return found.partition { |order| order.date >= today } if @sort != SORTS["pickup"] || @descending

      at = found.bsearch_index { |order| order.date >= today } || found.size
      [found.drop(at), found.first(at)]
    end

    # The orders of a part are in the order of their pickup already.
    def look
      found = in_part(part)
      found = found.select { |order| fits?(order) } if searching?
      found = found.sort_by(&@sort) unless @sort == SORTS["pickup"]
      @descending ? found.reverse : found
    end

    def in_part(name) = PARTS.fetch(name).call(@orders, today)

    # Years of orders go through here at each letter that somebody types.
    def fits?(order) = (@typed.empty? || order.words.include?(@typed) || numbered?(order)) && (flavors.empty? || (flavors - order.cake.flavors).empty?) && (rule.nil? || rule.fits?(order))

    # The whole number, since a part of one is in hundreds of others.
    def numbered?(order) = order.number == @digits || order.label.casecmp?(@number)
  end
end
