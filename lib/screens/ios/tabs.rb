# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "beside"
require_relative "calendar"
require_relative "cakes"
require_relative "due_banner"
require_relative "order_screen"
require_relative "oven_sheet"
require_relative "pantry_screen"
require_relative "search"
require_relative "settings"
require_relative "shelf_sheet"
require_relative "showpiece_fields"
require_relative "takers_screen"
require_relative "today"

module Bakery
  module IOS
    # The parts of the bakery, one for each tab. An order opens in the tab where somebody
    # is, so that going back leads to where they came from.
    class Tabs < C::UITabBarController
      # In seconds, before the screens of the other tabs are made, and between two of them.
      QUIET = 0.5

      attr_accessor :counter
      # The OrderActions of these screens.
      attr_reader :actions

      def self.for(counter)
        new.tap do |tabs|
          tabs.counter = counter
          counter.tabs = tabs
          tabs.fill
        end
      end

      def fill
        @actions = OrderActions.new(counter, self)
        self.tabs = Tabs.parts(counter, @actions)
        # Whoever drags an order over a tab for a moment gets there with it.
        tab_bar.spring_loaded = true
        self.tab_bar_minimize_behavior = C::UITabBarMinimizeBehaviorOnScrollDown
        @oven = OvenGlance.new(counter, self)
        @due = DueBanner.new(counter)
        counter.help&.when_moved { show_due_again }
        add_look_key
        register_for_trait_changes([C::UITraitVerticalSizeClass, C::UITraitPreferredContentSizeCategory], with_action: :show_glance)
        register_for_trait_changes([C::UITraitVerticalSizeClass, C::UITraitPreferredContentSizeCategory, C::UITraitUserInterfaceStyle], with_action: :show_due_again)
        show_glance
      end

      # The parts of the bakery. UIKit keeps the block of each for as long as the app runs, so they
      # are made here, where they don't have the tabs.
      def self.parts(counter, actions)
        [
          part(:today, "birthday.cake") { Beside.for(Today.for(counter, actions), together: counter.keeping&.together(counter)) },
          part(:calendar, "calendar") { Beside.for(Calendar.for(counter, actions)) },
          part(:pantry, "cabinet") { Beside.for(PantryScreen.for(counter), ["cabinet", Named[:places, :no_shelf_open], Named[:places, :choose_a_shelf_from_the_list]]) },
          part(:cakes, "photo.on.rectangle") { Kit.navigation(Cakes.for(counter)) },
          C::UISearchTab.alloc.init_with_view_controller_provider { |_tab| Beside.for(Search.for(counter, actions), ["magnifyingglass", Named[:places, :nothing_open], Named[:places, :choose_an_order_or_a_customer]]) }
        ]
      end

      def self.nothing = [tab("", "birthday.cake", "") { C::UIViewController.new }]
      # What a device remembers of where somebody was has the identifier.
      def self.part(name, symbol, &) = tab(Named[:places, name], symbol, name.to_s.capitalize, &)
      def self.tab(title, symbol, identifier) = C::UITab.alloc.init_with_title(title, image: Kit.symbol(symbol), identifier:) { |_tab| yield }

      # Command-R asks for what is new, as pulling a list down does.
      def look_for_changes(_command) = Looking.start(counter.share, C::WeakRef.new(front))

      # UIKit tells screens that somebody has let go of about a turn of the iPhone too.
      def show_glance = @oven&.show
      # Tells whoever is at work here of what is due. A sheet that comes later would cover it.
      def show_due = @due&.show
      def show_due_again = C.on_main_async { @due&.show_again }

      def open(number)
        screen = OrderScreen.for(counter, @actions, number)
        here = selected_view_controller
        here.is_a?(Beside) ? here.open(screen) : here.push_view_controller(screen, animated: true)
      end

      # Where somebody is, to bring them back there: the tab, and the order open in it.
      def place
        here = selected_view_controller
        open = here.is_a?(Beside) ? here.open_screen : here.top_view_controller
        { "tab" => selected_tab.identifier, "order" => open.is_a?(OrderScreen) ? open.number : nil }.compact
      end

      # Goes back to a place. Somebody can have canceled the order since, elsewhere.
      def place=(place)
        tab = tab_for_identifier(place["tab"].to_s) or return
        self.selected_tab = tab
        number = place["order"]
        open(number) if number && counter.house.there?(number)
      end

      # A sheet for a new order. `begun` is what somebody chose already, as House#draft has it.
      def new_order(**begun)
        missing = missing_for_draft(**begun) and return ask_for_flavor(missing) { new_order(**begun) }

        present(DraftSheet.for(counter.house, counter.house.draft(**begun), OrderFields, counter.help))
      end

      # What the bakery lacks for a new order or showpiece, a ViewModels::Nothing, or nil. `begun` is what somebody chose already.
      def missing_for_draft(**begun)
        controller, shown = counter.house.at_work
        controller.look_for_draft(**begun)
        shown.missing
      end

      # A sheet for a cake to show: a new one, perhaps `like` that of an order, or with an id, the
      # one that there is.
      def edit_showpiece(id = nil, like: nil)
        missing = (missing_for_draft(like:) unless id) and return ask_for_flavor(missing) { edit_showpiece }

        present(DraftSheet.for(counter.house, counter.house.showpiece(id, like:), ShowpieceFields, counter.help))
      end

      # On top of the list of the tab where somebody is, which is Search.
      def show_customers(actions)
        list = selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary)
        list.push_view_controller(Customers.for(counter, actions), animated: true)
      end

      def show_settings
        @settings = Settings.new(counter)
        present(@settings.sheet)
        counter.share.first.seen
      end

      # What a result of the system's search is of, in the tab that has its kind.
      def show_customer(id)
        self.selected_tab = tabs.last_object
        selected_view_controller.open(CustomerScreen.for(counter, @actions, id))
      end

      def show_showpiece(id)
        self.selected_tab = tab_for_identifier("Cakes")
        selected_view_controller.top_view_controller.show_one(id)
      end

      # Goes on with a search that somebody began outside of the app.
      def search_for(words)
        self.selected_tab = tabs.last_object
        list = selected_view_controller.view_controller_for_column(C::UISplitViewControllerColumnPrimary)
        list.pop_to_root_view_controller_animated(false)
        list.top_view_controller.look_for(words)
      end

      # Does what somebody chose in the place of an empty list, or in the bar of Today.
      def go_on(act)
        case act
        when :new_order then new_order
        when :new_order_on_day then new_order_on_day
        when :new_showpiece then edit_showpiece
        when :put_back then counter.house.at_work.first.put_back_beginnings
        when :oven then show_oven
        else show_settings
        end
        @settings.add_ingredient if act == :new_ingredient
        @settings.add_flavor if act == :new_flavor
        @settings.show_people if act == :people
      end

      def new_order_on_day
        controller, shown = counter.house.plan
        controller.look
        new_order(pickup: shown.pickup)
      end

      def show_oven = present(OvenSheet.for(counter, @actions))
      # The orders that take an ingredient, by its key, as a screen to put where somebody is.
      def takers(key) = TakersScreen.for(counter, @actions, key)
      # The sheet for a delivery, a count, or a loss, which leads to those orders too.
      def write_down(key) = present(shelf_sheet(key))
      def shelf_sheet(key) = ShelfSheet.for(*counter.house.shelf_entry(key), counter.help, takers: Tabs.listing(C::WeakRef.new(self), key))

      # Made here, since UIKit keeps the sheet with what it can lead to.
      def self.listing(tabs, key) = -> { tabs.takers(key) }
      def present(sheet) = front.present_view_controller(sheet, animated: true, completion: -> { show_due })

      # The screen that nothing covers.
      def front
        front = self
        front = front.presented_view_controller while front.presented_view_controller
        front
      end

      # Has every screen that somebody has open take in what changed.
      def refresh(what)
        each_screen(self) { |screen| screen.hear(what) }
        @oven.show
      end

      # Makes the screens of the tabs that nobody has gone to yet, one in each turn, and then an order and
      # the customers, which go again. Otherwise the first look into a tab takes up to 0.2 s on an iPhone,
      # and the first of these two 0.05 s more than the next. A timer such as this one waits while
      # somebody scrolls.
      def get_ready
        waiting = [*tabs.to_a.reject { |tab| tab == selected_tab }.map { |tab| -> { tab.view_controller } }, -> { an_order }, -> { Customers.for(counter, @actions) }]
        C::NSTimer.scheduled_timer_with_time_interval(QUIET, repeats: true) { |timer| counter && waiting.any? ? make(waiting.shift.call) : timer.invalidate }
      end

      # Lets go of every screen, once another bakery has others in their place.
      def let_go
        screens = []
        each_screen(self) { |screen| screens << screen }
        # First out of the tabs, also those that nobody has been to, whose tabs UIKit keeps. An order that
        # leaves its navigation controller while that is in a tab would go twice at once, and UIKit complains.
        child_view_controllers.to_a.each { |screen| screen.is_a?(Beside) ? screen.let_go : screen.view_controllers = [] }
        screens.each(&:let_go)
        set_bottom_accessory(nil, animated: false)
        # UIKit keeps the selected one until another is.
        self.tabs = Tabs.nothing
        self.selected_tab = tabs.first_object
        [@actions, @oven, @due, counter].each(&:let_go)
        @actions = @oven = @due = @settings = self.counter = nil
      end

      private

      # Says that the bakery has no flavor. The block goes on once somebody has put the first ones back.
      def ask_for_flavor(missing)
        Kit.offer(front, missing) do |act|
          go_on(act)
          yield if act == :put_back
        end
      end

      def add_look_key
        return unless Kit.looked(counter.share).news

        key = C::UIKeyCommand.key_command_with_input("r", modifier_flags: C::UIKeyModifierCommand, action: :look_for_changes)
        key.title = Named[:places, :look_for_changes]
        add_key_command(key)
      end

      # The order that somebody most likely opens first, or nil.
      def an_order
        controller, shown = counter.house.next_pickups
        controller.look(1)
        shown.lines.first&.then { |line| OrderScreen.for(counter, @actions, line.id) }
      end

      def make(screen)
        return if screen.nil? || screen.view_loaded?

        screen.view.frame = view.bounds
        screen.view.layout_if_needed
      end

      def each_screen(controller, &)
        controller.child_view_controllers.each { |child| each_screen(child, &) }
        yield controller if controller.is_a?(Screen) && controller.view_loaded?
        presented = controller.presented_view_controller
        each_screen(presented, &) if presented && presented.presenting_view_controller == controller
      end
    end
  end
end
