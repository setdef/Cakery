# frozen_string_literal: true

require_relative "forms"
require_relative "settings"

module Bakery
  # What the repositories read in the book, in the bakery's own terms: an order, a customer, or who paid what.
  # The fields that the facts have for each stay in here.
  module Reading
    # What a field that another device wrote says, for those whose value the bakery has another form for.
    SAYS = {
      "sizes" => ->(sizes) { sizes.map { |sides| Size.of(sides) } }, "recipes" => ->(recipes) { recipes.map(&:last) },
      "pickup" => ->(time) { Order.time(time) }, "work" => ->(work) { work.fetch("stage") }
    }.freeze

    # The ids of the things of a kind. One is there from the change that made it to one that takes it away.
    def ids(kind) = facts.all(kind).filter_map { |id, fields| id if fields["here"] }
    # Those of the sample.
    def samples(kind) = facts.all(kind).filter_map { |id, fields| id if fields["here"] && fields["sample"] }
    def here?(kind, id) = facts[[kind, id]]["here"] ? true : false
    def sample?(kind, id) = facts[[kind, id]]["sample"] || false
    # Whether anything was ever written of it, also of one that is gone.
    def heard_of?(kind, id) = !facts[[kind, id]].empty?

    # The numbers of the orders by their ids, and that of one.
    def numbers = facts.all("order").filter_map { |id, fields| [id, fields["number"]] if fields["here"] }.to_h
    def number(id) = facts[["order", id]]["number"]
    # The name of the stage that somebody left an order at. By the clock it can be at another.
    def stage(id) = facts[["order", id]]["work"]["stage"]

    # An order as it is `now`, for one of the `customers`, by their ids, or for one whom the book has lost. The
    # block gives a flavor by its id.
    def order(id, customers:, label:, received:, now:, &)
      fields = facts[["order", id]]
      whose = fields["customer"]
      Forms.order(id, fields, customer: customers[whose] || customer(whose), label:, received:, now:, alike: @alike ||= Forms::Alike.new, &)
    end

    def customers = facts.all("customer").filter_map { |id, fields| [id, Forms.customer(id, fields)] if fields["here"] }.to_h
    # A customer, also one who is gone.
    def customer(id) = Forms.customer(id, facts[["customer", id]])
    def named?(customer) = !facts[["customer", customer]]["name"].to_s.empty?
    def forgotten?(customer) = facts[["customer", customer]]["forgotten"] ? true : false

    # A flavor, also one that nobody bakes any more, with what is known of each ingredient, also of one that
    # has left the shelves.
    def flavor(id)
      fields = facts[["flavor", id]]
      Forms.flavor(id, fields, fields["takes"].to_h.to_h { |one, _| [one, ingredient(one, 0)] })
    end

    # An ingredient, with so much of it that ever came in.
    def ingredient(id, stock) = Forms.ingredient(id, facts[["ingredient", id]], stock)
    # How much a count of its shelf added to an ingredient, or took off, and the ids of those that somebody
    # counted.
    def correction(id) = facts[["ingredient", id]]["correction"] || 0
    def counted = facts.all("ingredient").filter_map { |id, fields| id if fields["here"] && fields["correction"] }

    # A cake that shows as an idea, or nil once it doesn't. The block is as above.
    def idea(id, &)
      fields = facts[["idea", id]]
      Idea.new(id:, name: Forms.text(fields["name"]), cake: Forms.cake(fields, &)) if fields["here"]
    end

    # Calls the block with each payment: its id, the order, and the cents.
    def each_payment = facts.all("payment").each { |id, fields| yield(id, fields["order"], fields["cents"]) if fields["here"] }
    # A payment, or nil when somebody took it back, and the order that it was for in either case.
    def payment(id) = facts[["payment", id]].then { |fields| Payment.new(id, fields["order"], fields["cents"], fields["at"]) if fields["here"] }
    def paid_for(id) = facts[["payment", id]]["order"]

    # Calls the block with each delivery: its id, the ingredient, the amount, and whether it is of the sample.
    def each_delivery = facts.all("delivery").each { |id, fields| yield(id, fields["ingredient"], fields["amount"], fields["sample"] ? true : false) if fields["here"] }
    # The ingredient of one, and the amount, or nil when it is gone.
    def delivery(id) = facts[["delivery", id]].then { |fields| [fields["ingredient"], fields["amount"]] if fields["here"] }

    def prices = Forms.prices(settings)
    # What a cake goes through in the oven, or nil until somebody has set that.
    def phases = settings["phases"]&.then { |phases| Forms.phases(phases) }
    # Another setting, by its name, or nil until somebody has said something.
    def setting(name) = settings[name.to_s]

    # What the people are called who work here, by their ids, all of them who ever did something, and the id
    # of the one who wrote what a field of a thing has.
    def names = facts.all("person").select { |_, fields| fields["here"] }.transform_values { |fields| Forms.text(fields["name"]) }
    def active = facts.people
    def writer(kind, id, field) = facts.by([kind, id], field)

    # What other devices wrote into the fields of a thing, and lost there: by the field, each value with the id of
    # whoever wrote it.
    def others(kind, id) = facts[[kind, id]].keys.to_h { |field| [field, facts.apart([kind, id], field).map { |one| [says(field, one.value), one.writer.by] }] }

    # The kinds and the ids of what some changes wrote to.
    def things_in(changes) = changes.flat_map { |change| change.writes.keys }.uniq

    # Has things of the sample be the bakery's from now on. All of each is written again, for the devices that
    # never had the sample.
    def keep(act, things) = write(act, things.to_h { |key| [key, { **facts[key], "sample" => nil }] }, whole: true)

    private

    def settings = facts[Settings::PLACE]
    def says(field, value)
      read = SAYS[field]
      read && !value.nil? ? read.call(value) : value
    end
  end
end
