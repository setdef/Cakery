# frozen_string_literal: true

require_relative "presenters"
require_relative "../adapters/baking/controller"
require_relative "../adapters/customers/contact_presenter"
require_relative "../adapters/orders/cancellation_presenter"
require_relative "../adapters/orders/controller"
require_relative "../adapters/orders/draft_presenter"
require_relative "../adapters/orders/form_presenter"
require_relative "../adapters/orders/order_page_presenter"
require_relative "../adapters/orders/order_presenter"
require_relative "../adapters/orders/photo_presenter"
require_relative "../adapters/orders/pickup_event_presenter"
require_relative "../adapters/orders/question_presenter"
require_relative "../adapters/orders/regulars_presenter"
require_relative "../adapters/orders/ticket_presenter"
require_relative "names_at_hand"
require_relative "../bakery/baking/answer_for_cake"
require_relative "../bakery/common/write_down"
require_relative "../bakery/customers/choose_contact"
require_relative "../bakery/orders/draft_order"
require_relative "../bakery/orders/edit_order"
require_relative "../bakery/orders/look_up_order"
require_relative "../bakery/orders/take_order"
require_relative "../bakery/orders/fill_in_order"
require_relative "../bakery/orders/move_order_on"
require_relative "../bakery/orders/print_ticket"
require_relative "../bakery/orders/see_cancellation"
require_relative "../bakery/orders/see_draft"
require_relative "../bakery/orders/see_order"
require_relative "../bakery/orders/see_order_form"
require_relative "../bakery/orders/see_order_page"
require_relative "../bakery/orders/see_photo"
require_relative "../bakery/orders/see_pickup_event"
require_relative "../bakery/orders/see_regulars"
require_relative "../bakery/orders/settle_order"

module Bakery
  # Puts together what a screen has of one order: to read it, to move it along, and to fill it in. Each method gives a controller and
  # its view model, and those of a form a third thing, `parts`, a hash with such a pair for each thing that is filled in by itself.
  class OrdersAtHand
    # `records` are the Records of the bakery, and `acts` the Acts of the screens. `customers` is a KnowCustomers, `allergens` a KnowAllergens,
    # `cautions` a Cautions, `advance` an AdvanceOrder, `photos` the PhotosOnTheWay, and `links` a CalendarMark.
    def initialize(records, acts:, customers:, allergens:, cautions:, advance:, photos:, links:)
      @records = records
      @acts = acts
      @customers = customers
      @allergens = allergens
      @cautions = cautions
      @advance = advance
      @photos = photos
      @links = links
      @answers = AnswerForCake.new(orders: records.orders, clock: records.clock, permission: records.staff, acts:)
    end

    # Whether an order is in the book, by its id. The others give nil once somebody undid taking it.
    def there?(id) = @records.orders.there?(id)
    # The order as it stands, all that somebody asks about it, its photo, its ticket for the kitchen, and the event of its pickup.
    def order(id) = found(id) do |look|
      see, settle, shown = at_hand(look, edit = edit(id))
      [Controllers::Order.new(see, edit, settle, @answers), shown]
    end
    def page(id) = found(id) { |look| page_of(look) }
    def photo(id) = found(id) { |look| photo_of(look) }
    def ticket(id) = found(id) { |look| ViewModels::Ticket.new.then { |shown| looking(PrintTicket.new(look, Presenters::TicketPresenter.new(shown)), shown) } }
    def pickup_event(id) = found(id) { |look| ViewModels::PickupEvent.new.then { |shown| looking(SeePickupEvent.new(look, orders: @records.orders, clock: @records.clock, output: Presenters::PickupEventPresenter.new(shown, @links)), shown) } }
    # Moving it on, and what to ask before it is canceled.
    def moving_on(id) = found(id) { |look| ViewModels::OrderQuestion.new.then { |shown| [Controllers::MovingOn.new(MoveOrderOn.new(look, @advance, Presenters::OrderQuestionPresenter.new(shown))), shown] } }
    def cancellation(id) = found(id) { |look| ViewModels::Cancellation.new.then { |shown| looking(SeeCancellation.new(look, Presenters::CancellationPresenter.new(shown)), shown) } }

    # A form for it, where each change counts at once.
    def form(id)
      found(id) do |look|
        edit = edit(id)
        fill = filling(edit)
        ViewModels::OrderForm.new.then { |shown| [Controllers::OrderForm.new(SeeOrderForm.new(fill, Presenters::OrderFormPresenter.new(shown)), fill), shown, parts(fill, look, edit)] }
      end
    end

    # A draft, as House#draft has it.
    def draft(id = nil, steps: nil, like: nil, showpiece: nil, **begun)
      draft = DraftOrder.new(id && edit(id), take: take_order, orders: @records.orders, customers: @records.customers, flavors: @records.flavors, showpieces: @records.showpieces, photos: @records.photos, cautions: @cautions, permission: @records.staff, steps:, like:, showpiece:)
      draft.begin_with(**begun)
      fill = filling(draft)
      shown = ViewModels::Draft.new
      output = Presenters::DraftPresenter.new(shown)
      [Controllers::Draft.new(SeeDraft.new(fill, output), fill, WriteDown.new(fill, output)), shown, parts(fill, draft, draft)]
    end

    private

    def found(id) = (yield LookUpOrder.new(id, orders: @records.orders, payments: @records.payments, staff: @records.staff, photos: @records.photos, cautions: @cautions, advance: @advance) if there?(id))
    def edit(id) = EditOrder.new(id, orders: @records.orders, customers: @records.customers, flavors: @records.flavors, payments: @records.payments, photos: @records.photos, bell: @records.bell, clock: @records.clock, acts: @acts)
    def take_order = TakeOrder.new(orders: @records.orders, customers: @records.customers, flavors: @records.flavors, payments: @records.payments, settings: @records.settings, clock: @records.clock, acts: @acts)
    def filling(edit) = FillInOrder.new(edit, customers: @customers, allergens: @allergens, photos: @photos, permission: @records.staff, orders: @records.orders, flavors: @records.flavors, showpieces: @records.showpieces)
    def looking(see, shown) = [Controllers::Looking.new(see), shown]

    # What a controller needs to have an order seen and settled, and the view model. `look` is a LookUpOrder, and `edit` an EditOrder, or
    # both are a DraftOrder.
    def at_hand(look, edit)
      shown = ViewModels::Order.new
      output = Presenters::OrderPresenter.new(shown)
      [SeeOrder.new(look, @answers, output), SettleOrder.new(edit, output), shown]
    end

    def settling(look, edit) = at_hand(look, edit).then { |see, settle, shown| [Controllers::Settling.new(see, edit, settle), shown] }

    def page_of(look) = ViewModels::OrderPage.new.then { |shown| looking(SeeOrderPage.new(look, @answers, Presenters::OrderPagePresenter.new(shown)), shown) }
    def photo_of(look) = ViewModels::Photo.new.then { |shown| looking(SeePhoto.new(look, @photos, Presenters::PhotoPresenter.new(shown)), shown) }

    # The order itself is among them, to read and to settle.
    def parts(fill, look, edit)
      {
        flavors: NamesAtHand.of(fill.flavors, -> { fill.chosen_flavors }) { |names| fill.set_flavors(names) },
        allergies: NamesAtHand.of(fill.allergens, -> { fill.chosen_allergies }) { |allergies| fill.change_customer(allergies:) },
        regulars: ViewModels::Regulars.new.then { |shown| looking(SeeRegulars.new(fill, Presenters::RegularsPresenter.new(shown)), shown) },
        fitting: ViewModels::Fitting.new.then { |shown| looking(SeeFitting.new(fill, Presenters::FittingPresenter.new(shown)), shown) },
        contact: ViewModels::ContactQuestion.new.then { |shown| [Controllers::ContactChoice.new(ChooseContact.new(fill, Presenters::ContactPresenter.new(shown))), shown] },
        photo: photo_of(look), order: settling(look, edit), page: page_of(look)
      }
    end
  end
end
