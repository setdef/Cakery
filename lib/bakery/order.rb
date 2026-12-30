# frozen_string_literal: true

require "date"
require_relative "bill"
require_relative "cake"
require_relative "customer"
require_relative "prices"
require_relative "settlement"
require_relative "work"

module Bakery
  # Money that a customer paid for an order, in cents, or less than nothing for what they got back, and
  # when, in seconds.
  Payment = Data.define(:id, :order, :cents, :at)

  # An order for a cake, as it stands. Whoever changes one gets another in its place. The amounts of money are in cents.
  #
  # `number` is what people call it, which `label` tells from another order of that number.
  # `photo` is the name of a picture among the bakery's photos, or nil.
  # `pickup` can be given as the text that the book has of it (CLOCK).
  # `received` is what the customer has paid. `fee` is what a customer who canceled owes for
  # the work, and nil for an order that stands.
  #
  # The order has what its customer said of their `allergies` for this cake, whatever becomes of what the bakery knows of them.
  # `allergy_free` is whether they said that they have none, and nil until then: nobody may take silence for that. `settled` is a
  # Settlement, or nil.
  #
  # It isn't a Data, though it is used as one. Ruby makes several objects for each Data with so many
  # parts, and an app opens with the orders of years.
  class Order
    # A pickup by the clock on the wall. Noon at the bakery is noon, wherever the device is and whatever becomes
    # of summer time.
    CLOCK = "%Y-%m-%dT%H:%M"
    # The time of such a text. It goes by the places of the numbers, since a search for them takes twice as
    # long, and years of orders have a time each.
    def self.time(text) = Time.new(text[0, 4].to_i, text[5, 2].to_i, text[8, 2].to_i, text[11, 2].to_i, text[14, 2].to_i)

    # An order for nobody, which says what a cake costs by a price list.
    def self.quote(cake, prices, time) = new(customer: Customer.new(name: ""), pickup: time, cake:, prices:)

    attr_reader :id, :number, :label, :customer, :cake, :notes, :photo, :rush, :discount, :prices, :received, :work, :fee, :allergy_free, :settled

    def initialize(customer:, pickup:, id: nil, number: 0, label: number.to_s, cake: Cake.new, notes: "", photo: nil, rush: false, discount: 0, prices: Prices.new,
                   received: 0, work: Work.new, fee: nil, allergies: nil, allergy_free: nil, settled: nil)
      # What was worked out of an order stays so, since another order takes its place when it
      # changes. A list of years of them asks for the price of each again and again.
      @known = {}
      @given = pickup
      @id = id
      @number = number
      @label = label
      @customer = customer
      @cake = cake
      @notes = notes
      @photo = photo
      @rush = rush
      @discount = discount
      @prices = prices
      @received = received
      @work = work
      @fee = fee
      @allergies = allergies
      @allergy_free = allergy_free
      @settled = settled
      freeze
    end

    # Another order, with some parts changed.
    def with(**parts) = Order.new(**given, **parts)
    # The order with another cake. One with other tiers, sizes, or flavors, or in another shape, has to be
    # baked anew once the first is in the oven or out of it, unless it is again what was baked. What the
    # first one took is used up. One at a stage of a later version's stays there, with a warning, since
    # nobody knows here what becomes of it.
    def with_cake(cake)
      anew = stage.known? && stage.between?(Stage::BAKING, Stage::READY) && cake.dough != self.cake.dough && cake.dough != work.baked
      with(cake:, work: anew ? work.with(stage: Stage::ORDERED) : work)
    end

    # The order once its customer cancels it, for a fee, and once somebody takes it up again.
    def cancel(fee) = with(fee: fee.clamp(0..))
    def reinstate = with(fee: nil)
    # What a customer who cancels now owes, unless somebody says another fee: nothing
    # before the work has begun, and then the price.
    def usual_fee = used.empty? ? 0 : price

    # The order at its next stage. Its cake takes from the pantry as it goes into the oven, `phases` being what that is set to, on top
    # of what one before it took.
    def go_on(phases, now)
      stage = self.stage.succ or raise ArgumentError, "order #{label} was handed over"
      with(work: stage == Stage::BAKING ? work.bake(cake, phases, now) : work.with(stage:))
    end

    # The order once somebody took its cake out of the oven, and while that needs some more minutes from now on.
    def taken_out = with(work: work.with(stage: Stage::DECORATING))
    def bake_on(minutes, now) = with(work: work.bake_on(minutes, now))

    def to_h = given.merge(pickup:)
    def ==(other) = other.is_a?(Order) && to_h == other.to_h
    alias eql? ==
    def hash = to_h.hash

    def stage = work.stage
    def used = work.used
    def canceled = !fee.nil?

    def bill = Bill.new(self)
    def price = @known[:price] ||= fee || bill.total
    # Less than nothing is what the bakery has to give back.
    def owed = price - received
    def paid = owed <= 0
    # Whether the customer has to pay something. Otherwise the bakery gives back what is owed.
    def to_take? = owed.positive?
    # A payment for it at a time, which has an id of its own, or less than nothing for money that the customer gets back.
    def payment(id, cents, now) = Payment.new(id, self.id, cents, now.to_i)
    # Whether somebody can say that it is paid, or that it isn't: there is money to take, or some that was paid.
    def payable? = to_take? || received.positive?
    # Whether whoever hands the cake over next has yet to get money for it.
    def leaves_unpaid? = !canceled && stage.succ == Stage::HANDED_OVER && to_take?
    # Whether somebody has yet to come for it.
    def to_come?(now) = !canceled && stage != Stage::HANDED_OVER && pickup > now
    # When somebody comes for it, and the same as the text that the book has, by which orders are
    # in the order of their pickup. The text comes first: iOS takes a tenth of a millisecond to
    # find the time of one, and an app opens with those of years.
    def pickup = @known[:pickup] ||= @given.then { |given| given.is_a?(String) ? Order.time(given) : given }
    def clock = @known[:clock] ||= @given.then { |given| given.is_a?(String) ? given : given.strftime(CLOCK) }
    def date = @known[:date] ||= Date.new(clock[0, 4].to_i, clock[5, 2].to_i, clock[8, 2].to_i)
    # The words that somebody can look for it by, in small letters: the customer's name, the
    # message, and the flavors.
    def words = @known[:words] ||= [customer.name, cake.message, *cake.flavors].join("\n").downcase
    # What the customer is allergic to: what they said for this cake, and whatever else the bakery knows of them by now.
    def allergies = @allergies.to_a | customer.allergies
    # Whether somebody has asked them.
    def asked? = allergy_free == true || allergies.any?
    # What the customer is allergic to that the cake contains.
    def dangers = allergies.select { |allergy| cake.contains.any? { |one| Allergens.match?(allergy, one) } }
    # What the customer is allergic to of which nobody has said whether the cake contains it.
    def doubts
      others = allergies - dangers
      cake.recipes.all?(&:known?) ? others.reject { |allergy| Allergens.major?(allergy) } : others
    end

    # What nobody has settled of that. Until somebody has, and has asked the customer, no cake is baked, and none goes out
    # of the door.
    def unsettled = (dangers | doubts).then { |some| settled ? some - settled.settles(some, cake) : some }
    def safe? = asked? && unsettled.empty?
    # The next stages that nobody gets to while an allergy isn't settled.
    GUARDED = [Stage::BAKING, Stage::HANDED_OVER].freeze
    # Whether somebody has to settle that before the order can go on.
    def to_settle? = GUARDED.include?(stage.succ) && !canceled && !safe?
    # The order once somebody says that it is safe, or that the customer has no allergies where nobody had asked.
    def settle = asked? ? with(settled: Settlement.for(dangers | doubts, cake)) : with(allergy_free: true)
    # The order for somebody else, who has yet to be asked for it.
    def for_customer(customer) = with(customer:, allergies: customer.allergies, allergy_free: nil)

    # What it takes from the pantry: what has gone into it, and what a cake that waits to
    # be baked will take.
    def takes = to_bake? ? used.merge(cake.takes) { |_, *amounts| amounts.sum } : used
    # Whether the cake that was baked isn't the one that is ordered now.
    def baked_otherwise? = stage > Stage::ORDERED && work.of_another?(cake)
    # Whether its cake has yet to be baked.
    def to_bake? = !canceled && stage < Stage::BAKING
    # Whether it waits for the oven once more, since somebody changed what had gone in already.
    def to_bake_anew? = waits? && !work.baked.nil?
    # Whether it waits for the oven. Of a cake at a stage of a later version's, nobody knows that here.
    def waits? = !canceled && stage == Stage::ORDERED

    private

    def given = { id:, number:, label:, customer:, cake:, pickup: @given, notes:, photo:, rush:, discount:, prices:, received:, work:, fee:, allergies: @allergies, allergy_free:, settled: }
  end
end
