# frozen_string_literal: true

require_relative "output"
require_relative "../common/telling"

module Bakery
  # Somebody has an order of the book before them. This finds out about it what the order doesn't say itself.
  class LookUpOrder
    attr_reader :id

    # `orders` and `payments` are the repositories. `staff` answers `people`, `writer`, and `may_change?`, and `photos` has the pictures.
    # `cautions` is a Cautions, and `advance` an AdvanceOrder.
    def initialize(id, orders:, payments:, staff:, photos:, cautions:, advance:)
      @id = id
      @orders = orders
      @payments = payments
      @staff = staff
      @photos = photos
      @cautions = cautions
      @advance = advance
    end

    # False once somebody undid taking it.
    def there? = @orders.there?(id)
    # The order as it stands.
    def order = @orders.find(id) || raise(KeyError, "no order #{id}")

    def may_change? = @staff.may_change?
    # Whether somebody can say that it is paid, or that it isn't.
    def payable? = may_change? && order.payable?
    # Why it can't go on to its next stage, as AdvanceOrder has it, or nil.
    def hindrance = @advance.hindrance(order)
    # What somebody should know before they promise the cake, as Cautions has it.
    def warnings = @cautions.of(order)

    # The Output::Worker who took the order, or nil while only its owner has worked at the bakery.
    def taken_by = (Telling.worker(@staff.writer("order", id)) if @staff.people.several?)

    # What was paid and given back, each an Output::Payment. While only its owner has worked at the
    # bakery, it is one sum.
    def payments
      received = order.received
      return received.zero? ? [] : [Output::Payment.new(nil, received)] unless @staff.people.several?

      @payments.of(id).map { |payment| Output::Payment.new(Telling.worker(@staff.writer("payment", payment.id)), payment.cents) }
    end

    # What PhotosOnTheWay knows the order by.
    def photo_key = id
    # The bytes of the order's picture. They are nil while `photo_to_come?`, until the device
    # that has the picture shares it, when it is damaged, and when the order has none.
    def photo = order.photo&.then { |name| @photos[name] }
    def photo_to_come? = order.photo&.then { |name| photo.nil? && !@photos.damaged?(name) } || false
  end
end
