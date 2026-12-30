# frozen_string_literal: true

require_relative "../order"

module Bakery
  # What somebody asks of orders in a search by rules, such as that at least three tiers are
  # ordered, or that all of several rules hold.
  class Rule
    # What a rule can ask about, by the name that a search knows it by.
    FACTS = {
      "customer" => ->(order) { order.customer.name }, "message" => ->(order) { order.cake.message }, "tiers" => ->(order) { order.cake.tiers }, "price" => ->(order) { order.price / 100.0 },
      "stage" => ->(order) { order.stage.name }, "flavors" => ->(order) { order.cake.flavors }, "paid" => :paid.to_proc, "rush" => :rush.to_proc
    }.freeze
    # How it compares that with what somebody chose or typed.
    TESTS = { "at least" => :>=.to_proc, "at most" => :<=.to_proc, "is" => :==.to_proc, "contains" => ->(text, part) { text.downcase.include?(part.downcase) }, "has all of" => ->(names, wanted) { (wanted - names).empty? } }.freeze

    def self.on(fact, test, value)
      read = FACTS.fetch(fact)
      compare = TESTS.fetch(test)
      new { |order| compare.call(read.call(order), value) }
    end

    # Where all of some rules hold, or any of them.
    def self.all(rules) = new { |order| rules.all? { |rule| rule.fits?(order) } }
    def self.any(rules) = new { |order| rules.any? { |rule| rule.fits?(order) } }

    def initialize(&fits) = @fits = fits
    def fits?(order) = @fits.call(order)
  end
end
