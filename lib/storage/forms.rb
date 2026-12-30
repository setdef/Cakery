# frozen_string_literal: true

require_relative "../bakery/day"
require_relative "../bakery/pantry"

module Bakery
  # The forms that the bakery's things have in its book, where each is a Hash of fields
  # with texts, numbers, lists, and nothing else. A field keeps its meaning forever: another
  # meaning takes a field of another name, since every version of the app reads the book.
  module Forms
    PICKUP = /\A\d{4}-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12]\d|3[01])T(?:[01]\d|2[0-3]):[0-5]\d\z/

    # What this version notes of the work on an order.
    WORK = %w[stage used since phases baked].freeze

    module_function

    # A value as a field has it.
    def field(value)
      case value
      when Time then value.strftime(Order::CLOCK)
      when Customer then value.id
      when Flavor then [value.id, value.name, *value.more]
      when Work then { **value.to_h.except(:more).to_h { |part, one| [part.to_s, field(one)] }, **value.more }
      when Stage then value.name
      when Phase, Color, Package, Lettering, Settlement then value.to_field
      when Prices then value.to_h.transform_keys(&:to_s)
      when Array then value.map { |one| field(one) }
      else value
      end
    end

    # Fields of an order or a customer, from the parts that somebody changes.
    def fields(parts) = parts.to_h { |part, value| [part.to_s, field(value)] }

    # The fields of what somebody writes: all of a thing, or some parts of one. Fields as the book has them
    # already stay as they are.
    def of(written) = written.is_a?(Hash) ? { **fields(written.except(:cake)), **(written[:cake] ? cake_fields(written[:cake]) : {}) } : thing(written)

    # All fields of a customer, a flavor, an ingredient, or an idea. A thing is there while `here`
    # is true. How much there is of an ingredient is in its deliveries.
    def thing(value) = value.is_a?(Idea) ? { "here" => true, "name" => value.name, **cake_fields(value.cake) } : { "here" => true, **fields(value.to_h.except(:id, :stock, :parts, :more, *(:correction if value.is_a?(Ingredient) && value.correction.nil?))) }

    # A text that can be missing. Anything else is a later version's, and showing it as a text would make
    # something up.
    def text(value) = value.nil? || value.is_a?(String) ? value.to_s : raise(ArgumentError, "#{value.inspect} is no text")

    # The text of a pickup, once it is clear that it has a time. An order finds the time only when somebody
    # asks for it, and a bakery that can't be understood has to say so as it opens.
    def pickup(text) = PICKUP.match?(text) ? text : raise(ArgumentError, "#{text.inspect} is no time of pickup")
    def customer(id, fields) = Customer.new(id:, name: fields["forgotten"] ? "Forgotten Customer" : fields["name"] || "Unknown Customer", phone: text(fields["phone"]), allergies: fields["allergies"] || [])

    # A book that lost a line can lack fields of what the lines after it speak of.
    def ingredient(id, fields, stock)
      parts = { unit: fields["unit"], place: fields["place"], room: fields["room"], packages: fields["packages"]&.map { |one, several, holds, *more| Package.new(one:, several:, holds:, more:) } }
      Ingredient.new(id:, name: fields["name"] || Ingredient::UNKNOWN, contains: fields["contains"], stock: stock + (fields["correction"] || 0), correction: fields["correction"], **parts.compact)
    end

    def flavor(id, fields, parts) = Flavor.new(id:, parts:, **{ name: fields["name"], contains: fields["contains"], takes: fields["takes"], method: fields["method"], inches: fields["inches"] }.compact)
    def phases(fields) = fields.map { |kind, amount, *more| Phase.new(kind, amount, more) }
    # A later version can have prices that this one doesn't know.
    def prices(fields) = Prices.new(**fields.compact.transform_keys(&:to_sym).slice(*Prices.members))

    def work(fields, alike = Alike.new)
      used, since, baked = fields.values_at("used", "since", "baked")
      stage = Stage.named(fields["stage"]) || Stage.of_later_version(fields["stage"], baked: used.any? || since.positive? || !baked.nil?)
      more = fields.size > WORK.size ? fields.except(*WORK) : Work::NOTHING
      Work.new(stage:, used:, since:, phases: alike.phases(fields["phases"]), baked:, more:)
    end

    # The fields of a cake, with the sides of each tier, in inches.
    def cake_fields(cake) = { **fields(cake.to_h), "sizes" => cake.sizes.map(&:sides) }

    # The recipes are the ones that the block gives for an id, by the names of the order.
    def cake(fields, alike = Alike.new)
      recipes = fields["recipes"].map { |id, name, *more| (yield id).then { |flavor| flavor.name == name && more.empty? ? flavor : flavor.with(name:, more:) } }
      Cake.of_sizes(shape: fields["shape"], sizes: fields["sizes"].map { |sides| alike.size(sides) }, recipes:, icing: Color.of(fields["icing"]), message: text(fields["message"]), font: fields["font"], piping: fields["piping"],
                    lettering: fields["lettering"]&.then { |field| Lettering.of(field, text(fields["message"])) })
    end

    # The order as it is `now`, which a cake that is done goes by.
    def order(id, fields, customer:, label:, received:, now:, alike: Alike.new, &)
      Order.new(id:, label:, customer:, received:, cake: cake(fields, alike, &), number: fields["number"], pickup: pickup(fields["pickup"]), notes: text(fields["notes"]), photo: fields["photo"], rush: fields["rush"],
                discount: fields["discount"], prices: alike.prices(fields["prices"]), work: work(fields["work"], alike).at(now), fee: fields["fee"],
                allergies: fields["allergies"], allergy_free: fields["allergy_free"], settled: Settlement.of(fields["settled"]))
    end

    # Makes what many orders have alike, such as the prices, once for all of them. With years of
    # orders, Ruby otherwise makes hundreds of thousands of objects more as the app opens, and looks
    # at them in each collection.
    class Alike
      def initialize
        @prices = {}
        @phases = {}
        @sizes = {}
      end

      def prices(fields) = @prices[fields] ||= Forms.prices(fields)
      def phases(fields) = @phases[fields] ||= Forms.phases(fields).freeze
      def size(sides) = @sizes[sides] ||= Size.of(sides)
    end
  end
end
