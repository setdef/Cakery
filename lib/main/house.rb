# frozen_string_literal: true

require_relative "around"
require_relative "cards_at_hand"
require_relative "orders_at_hand"
require_relative "../adapters/baking/controller"
require_relative "../adapters/baking/marks_presenter"
require_relative "../adapters/baking/oven_presenter"
require_relative "../adapters/baking/plan_presenter"
require_relative "../adapters/baking/sheet_presenter"
require_relative "../adapters/baking/today_presenter"
require_relative "../adapters/orders/book_presenter"
require_relative "../adapters/orders/controller"
require_relative "../adapters/showpieces/controller"
require_relative "../adapters/pantry/entry_presenter"
require_relative "../adapters/pantry/low_presenter"
require_relative "../adapters/pantry/shelf_presenter"
require_relative "../bakery/pantry/fill_in_shelf"
require_relative "../bakery/pantry/see_pantry"
require_relative "../bakery/pantry/see_shelf"
require_relative "../adapters/customers/controller"
require_relative "../adapters/pantry/controller"
require_relative "../adapters/recipes/controller"
require_relative "../adapters/recipes/presenter"
require_relative "../adapters/customers/forgetting_presenter"
require_relative "../adapters/customers/page_presenter"
require_relative "../adapters/opening/at_work_presenter"
require_relative "../adapters/orders/dates_presenter"
require_relative "../adapters/orders/next_pickups_presenter"
require_relative "../adapters/orders/search_presenter"
require_relative "../adapters/showpieces/presenter"
require_relative "../adapters/showpieces/counter_presenter"
require_relative "../bakery/baking/answer_for_cake"
require_relative "../bakery/baking/print_plan"
require_relative "../bakery/baking/see_marks"
require_relative "../bakery/baking/see_plan"
require_relative "../bakery/baking/set_oven"
require_relative "../bakery/baking/see_oven"
require_relative "../bakery/baking/see_today"
require_relative "../bakery/common/know_allergens"
require_relative "../bakery/customers/see_customer"
require_relative "../bakery/customers/see_customers"
require_relative "../bakery/opening/begin_bakery"
require_relative "../bakery/opening/delete_sample"
require_relative "../bakery/opening/see_at_work"
require_relative "../bakery/orders/advance_order"
require_relative "../bakery/orders/cautions"
require_relative "../bakery/orders/search_orders"
require_relative "../bakery/orders/see_dates"
require_relative "../bakery/orders/see_next_pickups"
require_relative "../bakery/orders/see_orders"
require_relative "../bakery/pantry/stock_pantry"
require_relative "../bakery/recipes/see_recipes"
require_relative "../bakery/recipes/stop_baking"
require_relative "../bakery/showpieces/see_showpieces"
require_relative "../bakery/showpieces/stop_showing"
require_relative "../bakery/customers/forget_customer"
require_relative "../bakery/customers/see_forgetting"
require_relative "../bakery/orders/photos_on_the_way"
require_relative "../bakery/staff/work_together"

module Bakery
  # All of the bakery that its screens are handed, and what puts it together. An app has one for the bakery that is open, and
  # no screen gets anything of the bakery from elsewhere.
  class House
    # What presents the counter that a cake on show stands on, for every screen.
    attr_reader :scenery

    # `records` are the Records of the bakery, and `presenters` those of the app, such as Presenters::Mac.
    # `history` remembers how to undo what somebody did. `keeper` forgets a customer in all
    # that is kept, or is nil where nothing is. `share` is a ShareBakery, or nil where the app can't share, and
    # `reminders` a RemindStaff, `photos` the PhotosOnTheWay, `pickups` a KeepPickups, and `search` a
    # KeepSearch.
    def initialize(records, history:, presenters:, keeper: nil, share: nil, reminders: RemindStaff.new(nil), photos: PhotosOnTheWay.new, pickups: KeepPickups.new(nil), search: KeepSearch.new)
      @records = records
      @history = history
      @presenters = presenters
      @keeper = keeper
      @acts = records.acts(history)
      @beginning = BeginBakery.new(ingredients: records.ingredients, flavors: records.flavors, orders: records.orders, acts: @acts)
      @share = share = share || ShareBakery.new(nil, beginning: @beginning, flavors: records.flavors, permission: records.staff)
      @coming = -> { share.to_come? }
      @customers = KnowCustomers.new(customers: records.customers, orders: records.orders)
      @plan_day = PlanDay.new(orders: records.orders, settings: records.settings, clock: records.clock, permission: records.staff, acts: @acts)
      cautions = Cautions.new(orders: records.orders, customers: records.customers, settings: records.settings, staff: records.staff, photos: records.photos, clock: records.clock)
      advance = AdvanceOrder.new(orders: records.orders, payments: records.payments, settings: records.settings, cautions:, clock: records.clock, permission: records.staff, acts: @acts)
      @run_oven = RunOven.new(orders: records.orders, settings: records.settings, advance:, clock: records.clock, permission: records.staff, acts: @acts)
      allergens = KnowAllergens.new(customers: records.customers, flavors: records.flavors, ingredients: records.ingredients)
      @orders = OrdersAtHand.new(records, acts: @acts, customers: @customers, allergens:, cautions:, advance:, photos:, links: presenters.links)
      @cards = CardsAtHand.new(records, acts: @acts, allergens:)
      reminders.history = history
      @staff = reminders
      @pickups = pickups
      @search = search
      @scenery = Presenters::CounterPresenter.new
    end

    # Calls the block after each change, with what changed: :orders, :pantry, or :oven. It hears of the
    # first two too once nothing is on its way from iCloud any more, since what an empty list says is
    # something else then.
    def watch(&heard)
      @records.bell.watch(&heard)
      coming = @share.to_come?
      @share.watch do
        before = coming
        coming = @share.to_come?
        %i[orders pantry].each(&heard) if before && !coming
      end
    end
    # Each of these gives a screen its controller, to tell what somebody does, and its view model, to read what there is to show. The
    # presenter loads that each time that the controller has the bakery looked at, or something done.

    # The bakery that somebody is at work in, whatever they look at there.
    def at_work
      shown = ViewModels::AtWork.new
      see = SeeAtWork.new(orders: @records.orders, flavors: @records.flavors, settings: @records.settings, permission: @records.staff, coming: @coming, output: Presenters::AtWorkPresenter.new(shown, @presenters.people))
      [Controllers::AtWork.new(see, @run_oven, @beginning), shown]
    end

    # The orders that somebody looks for, beginning in a part of the book: for a table, for a list with the first of them, and those that
    # customers come for next.
    def book(part = "This Week")
      ViewModels::OrderBook.new.then { |shown| [Controllers::OrderBook.new(SeeOrders.new(find_orders(part), coming: @coming, output: Presenters::OrderBookPresenter.new(shown))), shown] }
    end

    # A list shows a hundred rows without a wait, and typing finds the rest.
    def order_search(part = "All Orders", most: 100)
      ViewModels::OrderSearch.new.then { |shown| [Controllers::OrderSearch.new(SearchOrders.new(find_orders(part), most:, coming: @coming, output: Presenters::OrderSearchPresenter.new(shown))), shown] }
    end

    def next_pickups = ViewModels::NextPickups.new.then { |shown| [Controllers::NextPickups.new(SeeNextPickups.new(@records.orders, Presenters::NextPickupsPresenter.new(shown))), shown] }

    # How the bakery works, how it is shared, what somebody hears of while the app is closed, all pickups in a calendar, and what the
    # system's search finds.
    def settings = Around.settings(SetUpShop.new(settings: @records.settings, acts: @acts), delete_sample)
    def sharing = Around.sharing(@share, @presenters)
    def reminders = Around.reminders(@staff, shared: !@share.news.nil?, links: @presenters.links)
    def pickup_calendar = Around.pickup_calendar(@pickups)
    def search = Around.search(@search)

    # What comes next today, what bakes, the same with what waits for the oven, the day that somebody plans, which is one for all
    # screens, that on paper, and the marks of a calendar.
    def today = ViewModels::Today.new.then { |shown| [Controllers::Looking.new(SeeToday.new(WorkToday.new(orders: @records.orders, clock: @records.clock, permission: @records.staff), sharing: @share, output: Presenters::TodayPresenter.new(shown, @presenters.sharing))), shown] }
    def baking = ViewModels::Baking.new.then { |shown| [at_the_oven(SeeBaking, shown), shown] }
    def oven = ViewModels::OvenRoom.new.then { |shown| [at_the_oven(SeeOven, shown), shown] }
    def plan = ViewModels::DayPlan.new.then { |shown| [Controllers::Plan.new(SeePlan.new(@plan_day, coming: @coming, output: Presenters::PlanPresenter.new(shown)), @plan_day), shown] }
    def plan_sheet = ViewModels::PlanSheet.new.then { |shown| [Controllers::Looking.new(PrintPlan.new(@plan_day, Presenters::PlanSheetPresenter.new(shown))), shown] }
    def marks = ViewModels::Marks.new.then { |shown| [Controllers::Looking.new(SeeMarks.new(orders: @records.orders, settings: @records.settings, output: Presenters::MarksPresenter.new(shown))), shown] }

    # The shelves, how many run low, one shelf, and what somebody fills in for one: what came in, or as `way` has it, what they
    # counted or lost.
    def pantry
      output, shown = @presenters.pantry
      [Controllers::Pantry.new(see_pantry(output)), shown]
    end

    def low_shelves = ViewModels::LowShelves.new.then { |shown| [Controllers::Pantry.new(see_pantry(Presenters::LowShelvesPresenter.new(shown))), shown] }
    def shelf = ViewModels::ShelfPage.new.then { |shown| [Controllers::Shelf.new(SeeShelf.new(shelves: @records.shelves, orders: @records.orders, output: Presenters::ShelfPresenter.new(shown))), shown] }

    def shelf_entry(id, way = :came_in)
      ViewModels::ShelfForm.new.then { |shown| [Controllers::ShelfEntry.new(FillInShelf.new(stock_pantry, id, way:, output: Presenters::ShelfEntryPresenter.new(shown))), shown] }
    end

    # What the bakery bakes, who has ordered here, one of them, the cakes that it shows, and the orders of years, by their dates.
    def recipes
      stop = StopBaking.new(flavors: @records.flavors, acts: @acts)
      ViewModels::RecipesList.new.then { |shown| [Controllers::Recipes.new(SeeRecipes.new(flavors: @records.flavors, stop:, permission: @records.staff, coming: @coming, output: Presenters::RecipesPresenter.new(shown)), stop), shown] }
    end

    def customers
      output, shown = @presenters.customers
      [Controllers::Customers.new(SeeCustomers.new(known: @customers, permission: @records.staff, coming: @coming, output:)), shown]
    end

    def customer = ViewModels::CustomerPage.new.then { |shown| [Controllers::Customer.new(SeeCustomer.new(@customers, Presenters::CustomerPagePresenter.new(shown))), shown] }

    def showpieces
      shown = ViewModels::ShowpiecesList.new
      see = SeeShowpieces.new(showpieces: @records.showpieces, prices: @records.settings, clock: @records.clock, permission: @records.staff, coming: @coming, output: Presenters::ShowpiecesPresenter.new(shown))
      [Controllers::Showpieces.new(see, StopShowing.new(showpieces: @records.showpieces, acts: @acts)), shown]
    end

    def dates = ViewModels::DatesColumn.new.then { |shown| [Controllers::Dates.new(SeeDates.new(BrowseDates.new(orders: @records.orders, permission: @records.staff), coming: @coming, output: Presenters::DatesPresenter.new(shown))), shown] }

    # A form to put right what is known of a customer, by their id, or nil once they are gone. A form has a third thing beside its
    # controller and its view model, a hash with such a pair for each thing that is filled in by itself, such as the allergies.
    def customer_form(id) = @cards.customer(id)

    # One order, by its id, as OrdersAtHand has it. These are nil once somebody undid taking it.
    def there?(id) = @orders.there?(id)
    def order(id) = @orders.order(id)
    def order_page(id) = @orders.page(id)
    def photo(id) = @orders.photo(id)
    def ticket(id) = @orders.ticket(id)
    def pickup_event(id) = @orders.pickup_event(id)
    def moving_on(id) = @orders.moving_on(id)
    def cancellation(id) = @orders.cancellation(id)
    def form(id) = @orders.form(id)

    # A new order to fill in, or with an id, changes to the one that there is. It can begin with
    # a cake `like` that of another order or of a `showpiece`, for a `customer`, each by its id,
    # and at a time. `steps` remembers how to undo each step of it.
    def draft(id = nil, **) = @orders.draft(id, **)

    # Forms for a flavor, an ingredient, and a cake to show, each a new one or that of an id. A
    # new flavor can begin with a name, and a new showpiece with the cake of an order.
    def recipe(id = nil, name: nil) = @cards.recipe(id, name)
    def ingredient(id = nil) = @cards.ingredient(id)
    def showpiece(id = nil, like: nil) = @cards.showpiece(id, like)

    # What somebody hears before the bakery forgets a customer for good, with all that would undo it.
    def forgetting
      forget = ForgetCustomer.new(orders: @records.orders, customers: @records.customers, clock: @records.clock, permission: @records.staff, keeper: @keeper, history: @history)
      ViewModels::Forgetting.new.then { |shown| [Controllers::Forgetting.new(SeeForgetting.new(forget, Presenters::ForgettingPresenter.new(shown)), forget), shown] }
    end

    private

    # `kind` is SeeBaking or SeeOven.
    def at_the_oven(kind, shown)
      output = Presenters::OvenPresenter.new(shown)
      see = kind.new(@run_oven, output)
      Controllers::Oven.new(see, @run_oven, SetOven.new(@run_oven, see, output))
    end

    def find_orders(part) = FindOrders.new(orders: @records.orders, flavors: @records.flavors, clock: @records.clock, permission: @records.staff, part:)
    def delete_sample = DeleteSample.new(orders: @records.orders, payments: @records.payments, customers: @records.customers, deliveries: @records.deliveries, showpieces: @records.showpieces, acts: @acts)
    def see_pantry(output) = SeePantry.new(shelves: @records.shelves, orders: @records.orders, flavors: @records.flavors, permission: @records.staff, coming: @coming, output:)
    def stock_pantry = StockPantry.new(shelves: @records.shelves, ingredients: @records.ingredients, deliveries: @records.deliveries, acts: @acts, clock: @records.clock)
  end
end
