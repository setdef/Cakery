# frozen_string_literal: true

require "date"
require_relative "../common/telling"

module Bakery
  # What of the bakery the system's search finds: each order, each customer, and each cake that it
  # shows as an idea. Somebody can search a device without opening the app, so an entry has no more
  # than it takes to know one result from another: never a phone number, an allergy, money, or a
  # note.
  class SearchEntries
    # One result: its title, the text under it, the words that find it beside those, the Output::Look to
    # draw or nil, and how it ranks among the app's,
    # from 0 to 100, or nil.
    Entry = Data.define(:kind, :id, :title, :text, :words, :cake, :rank)

    KINDS = %w[order customer idea].freeze
    # How long after its pickup an order still has a drawing, in days. Years of them take a phone's
    # room, and an old one is seldom what somebody looks for.
    DRAWN_FOR = 365
    # The ranks go by the date of a pickup, in the hundred years from this one on, so that an order
    # of last year doesn't come before one of today, and no rank changes as time passes.
    FIRST = Date.new(2000, 1, 1)
    CENTURY = 36_525.0
    # A customer comes before their orders, and a showpiece after the orders of cakes like it.
    FIRST_OF_ALL = 100.0
    AFTER_ORDERS = 1.0

    # `orders`, `customers`, and `showpieces` are the repositories, and `clock` answers `today`. `words` presents a result: `order`, `customer`, and `idea` each give its title, and the text under it.
    def initialize(words, orders:, customers:, showpieces:, clock:)
      @repositories = { "order" => orders, "customer" => customers, "idea" => showpieces }
      @orders = orders
      @customers = customers
      @showpieces = showpieces
      @clock = clock
      @words = words
    end

    # The ids of all that there is, by its kind, those that somebody entered last at the end. Not all
    # of them have an entry. It takes no time to speak of, with years of orders.
    def candidates = @repositories.transform_values(&:ids)

    # Whether somebody entered it, and it can be found.
    def entered?(kind, id) = @repositories.key?(kind) && !@repositories.fetch(kind).sample?(id) && (kind != "customer" || @customers.named?(id))

    # What says something else once some things have changed, each a kind with an id, by its key. A
    # flavor's name is in what a showpiece says, and not in what an order says, which keeps the one that
    # it was sold with.
    def touched(things)
      own = things.select { |kind, _| KINDS.include?(kind) }.map { |thing| thing.join("/") }
      things.any? { |kind, _| %w[flavor ingredient].include?(kind) } ? own + @showpieces.ids.map { |id| "idea/#{id}" } : own
    end

    # The Entry of a thing, or nil when the search is to have nothing of it.
    def of(kind, id)
      case kind
      when "order" then order(id)
      when "customer" then customer(id)
      when "idea" then idea(id)
      end
    end

    private

    def order(id)
      order = @orders.find(id)
      return unless order && entered?("order", id)

      name = order.customer.name
      title, text = @words.order(name, Telling.to_find(order), order.pickup, order.canceled)
      Entry.new("order", id, title, text, said(name, order.label, order.cake), drawn(order), rank(order.date))
    end

    def customer(id)
      customer = @customers.find(id)
      return unless customer && entered?("customer", id)

      title, text = @words.customer(customer.name)
      Entry.new("customer", id, title, text, [customer.name], nil, FIRST_OF_ALL)
    end

    def idea(id)
      idea = @showpieces.find(id)
      return unless idea && entered?("idea", id)

      title, text = @words.idea(idea.name, Telling.cake(idea.cake))
      Entry.new("idea", id, title, text, said(idea.name, "", idea.cake), Telling.look(idea.cake), AFTER_ORDERS)
    end

    def said(name, number, cake) = [name, number, cake.message, *cake.flavors].reject(&:empty?)
    def drawn(order) = ((@clock.today - order.date).to_i > DRAWN_FOR ? nil : Telling.look(order.cake))
    def rank(date) = ((date - FIRST).to_i * 100 / CENTURY).clamp(0.0, 100.0)
  end
end
