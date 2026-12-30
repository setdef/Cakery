# frozen_string_literal: true

require "forwardable"
require_relative "filled_in"
require_relative "on_record"
require_relative "../lib/main/core"

# Puts together what the tests need of an order, as Main does it.
module OrderParts
  # An order of a bakery's Records, by its id or its number, with all that somebody does with it: a LookUpOrder, an EditOrder, and an
  # AdvanceOrder in one, for tests that go from one of these to the next.
  class OneOrder
    extend Forwardable

    attr_reader :id, :records, :advance_order

    def_delegators :@look, :order, :there?, :may_change?, :payable?, :hindrance, :warnings, :taken_by, :payments, :photo, :photo_to_come?, :photo_key
    def_delegators :@edit, :change, :change_cake, :change_customer, :say_allergy_free, :add_photo, :photo_moved, :settle, :cancel, :reinstate

    def initialize(records, key, history:)
      @records = records
      @id = OnRecord.id(records, key)
      @advance_order = OrderParts.advance(records, history:)
      @look = Bakery::LookUpOrder.new(id, orders: records.orders, payments: records.payments, staff: records.staff, photos: records.photos, cautions: OrderParts.cautions(records), advance: advance_order)
      @edit = OrderParts.edit_order(records, id, history:)
    end

    def number = order.number
    # Whether somebody has to add its picture again.
    def photo_damaged? = order.photo&.then { |name| records.photos.damaged?(name) } || false
    def usual_fee = order.usual_fee
    # Whether nobody has canceled it.
    def stands? = there? && !order.canceled
    # Takes money from the customer, or for less than nothing gives it back.
    def take_payment(cents = order.owed) = settle(cents.abs, back: cents.negative?)
    def to_settle = advance_order.to_settle(order)
    def advance(**) = advance_order.call(order, **)
    # Takes the money and hands the cake over, to undo as one.
    def hand_over_paid(**) = advance(**, paid: true)
  end

  def self.edit_order(records, id, history:) = Bakery::EditOrder.new(id, orders: records.orders, customers: records.customers, flavors: records.flavors, payments: records.payments, photos: records.photos, bell: records.bell, clock: records.clock, acts: records.acts(history))
  def self.cautions(records) = Bakery::Cautions.new(orders: records.orders, customers: records.customers, settings: records.settings, staff: records.staff, photos: records.photos, clock: records.clock)

  def self.advance(records, history:)
    Bakery::AdvanceOrder.new(orders: records.orders, payments: records.payments, settings: records.settings, cautions: cautions(records), clock: records.clock, permission: records.staff, acts: records.acts(history))
  end

  def self.take(records, history:) = Bakery::TakeOrder.new(orders: records.orders, customers: records.customers, flavors: records.flavors, payments: records.payments, settings: records.settings, clock: records.clock, acts: records.acts(history))

  # A draft of a new order, or of changes to the one of an id or a number.
  def self.draft(records, history:, number: nil, **more)
    edit = number && edit_order(records, OnRecord.id(records, number), history:)
    Bakery::DraftOrder.new(edit, take: take(records, history:), orders: records.orders, customers: records.customers, flavors: records.flavors, showpieces: records.showpieces, photos: records.photos, cautions: cautions(records), permission: records.staff, **more)
  end

  # What fills in the cake of an order, and all of one.
  def self.fill_in_cake(records, edit) = Bakery::FillInCake.new(edit, orders: records.orders, flavors: records.flavors, showpieces: records.showpieces, permission: records.staff)

  def self.fill_in(records, edit, customers:, photos: Bakery::PhotosOnTheWay.new)
    allergens = Bakery::KnowAllergens.new(customers: records.customers, flavors: records.flavors, ingredients: records.ingredients)
    Bakery::FillInOrder.new(edit, customers:, allergens:, photos:, permission: records.staff, orders: records.orders, flavors: records.flavors, showpieces: records.showpieces)
  end

  def self.find(records, **) = Bakery::FindOrders.new(orders: records.orders, flavors: records.flavors, clock: records.clock, permission: records.staff, **)
  def self.dates(records) = Bakery::BrowseDates.new(orders: records.orders, permission: records.staff)
  def self.today(records) = Bakery::WorkToday.new(orders: records.orders, clock: records.clock, permission: records.staff)
  def self.oven(records, history:) = Bakery::RunOven.new(orders: records.orders, settings: records.settings, advance: advance(records, history:), clock: records.clock, permission: records.staff, acts: records.acts(history))
  def self.answers(records, history:) = Bakery::AnswerForCake.new(orders: records.orders, clock: records.clock, permission: records.staff, acts: records.acts(history))

  # A form for the cake of an order, of what fills it in.
  def self.cake_form(fill)
    shown = Bakery::ViewModels::CakeForm.new
    FilledIn.new([Bakery::Controllers::CakeForm.new(Bakery::SeeCakeForm.new(fill, Bakery::Presenters::CakeFormPresenter.new(shown)), fill), shown])
  end

  # For a test that asks nothing of the oven.
  module NoOven
    def self.to(_id) = []
  end

  # How an order stands, all that somebody asks about it, its ticket, the event of its pickup, and what somebody hears before it moves on or
  # is canceled, each of a OneOrder or a DraftOrder.
  def self.now(edit) = shown(Bakery::ViewModels::Order, Bakery::Presenters::OrderPresenter) { |output| Bakery::SeeOrder.new(edit, NoOven, output) }
  def self.page(edit) = shown(Bakery::ViewModels::OrderPage, Bakery::Presenters::OrderPagePresenter) { |output| Bakery::SeeOrderPage.new(edit, NoOven, output) }
  def self.ticket(edit) = shown(Bakery::ViewModels::Ticket, Bakery::Presenters::TicketPresenter) { |output| Bakery::PrintTicket.new(edit, output) }
  def self.pickup_event(edit) = shown(Bakery::ViewModels::PickupEvent, Bakery::Presenters::PickupEventPresenter) { |output| Bakery::SeePickupEvent.new(edit, orders: edit.records.orders, clock: edit.records.clock, output:) }

  def self.shown(kind, presenter)
    kind.new.tap { |shown| yield(presenter.new(shown)).look }
  end

  # Moving an order on, and what there is to ask on the way.
  def self.moving_on(edit)
    question = Bakery::ViewModels::OrderQuestion.new
    [Bakery::Controllers::MovingOn.new(Bakery::MoveOrderOn.new(edit, edit.advance_order, Bakery::Presenters::OrderQuestionPresenter.new(question))), question]
  end
end
