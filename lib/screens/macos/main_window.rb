# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The office's window: the sidebar, the room that somebody chose there, and the selected order.
    class MainWindow < OrderCommands
      adopt :NSUserInterfaceValidations

      ITEMS = [Step::NSToolbarToggleSidebarItemIdentifier, Step::NSToolbarSidebarTrackingSeparatorItemIdentifier, "new", "more", Toolbar::SPACE, "together", "share", "search",
               "inspector separator", Toolbar::SPACE, Step::NSToolbarToggleInspectorItemIdentifier].freeze

      attr_reader :sidebar, :rooms, :form, :inspector

      def initialize(desk, office)
        super
        @rooms = { "Orders" => Orders.new(desk), "Week" => Week.new(desk), "Oven" => OvenRoom.new(desk) { |id| office.put_in(id) }, "Pantry" => PantryRoom.new(desk, office), "Recipes" => RecipesRoom.new(desk), "Showpieces" => Showpieces.new(desk, office), "Customers" => CustomersRoom.new(desk, office),
                   "By Date" => DatesRoom.new(desk) }
        @form = OrderForm.new(desk)
        @inspector = Inspector.with(form, rooms)
        @sidebar = Sidebar.new(desk, office) { |name| enter(name) }
        @total = Total.new(desk)
        split = split()
        together = office.together
        items = together ? ITEMS : ITEMS - ["together"]
        @toolbar = Toolbar.new(desk.memory.toolbar("office"), items, together:, more: %w[advance paid print export], desk:, split: split.split_view) { paper_text }
        @toolbar.when_searching { go_to_orders }
        @toolbar.when_searched { begin_in_list }
        @window = Build.window(split, size: Step::CGSize[1300, 760], toolbar: @toolbar.bar, style: Step::NSWindowStyleMaskFullSizeContentView)
        # Tab goes on into the inspector, and to whichever room and tab show.
        window.autorecalculates_key_view_loop = true
        window.delegate = self
        window.toolbar_style = Step::NSWindowToolbarStyleUnified
        window.add_titlebar_accessory_view_controller(room("Orders").rule_bar)
        desk.memory.window(window, "office")
        desk.memory.split(split.split_view, "office")
        go_to(desk.memory["room"] || "This Week")
        desk.watch do |what|
          window.title = desk.at_work.name if what == :orders
          desk.look_again if what == :search
        end
        window.title = desk.at_work.name
      end

      # Whoever opens the office can go through the orders with the arrow keys at once.
      def begin_in_list = (window.make_first_responder(room("Orders").table) if @desk.part?(@entered))

      # Blocks that each make a part that nobody has seen yet: a tab of the form, a room, and the rules.
      def unseen = [*form.unseen, *rooms.values.flat_map { |room| [-> { room.view }, -> { put_together(room) }] }, -> { room("Orders").rules }]

      def at_hand = @desk.at_hand
      # In the week, the plan of the chosen day, and elsewhere the ticket of the selected order.
      def paper = @entered == "Week" ? sheet.then { |plan| Paper.new(window, plan.title, plan.lines) } : ticket_paper

      # Chooses a part of the office, as a click in the sidebar does.
      def go_to(name) = sidebar.choose(name)
      def go_to_room(sender) = go_to(sender.title)

      # Shows an order among the others, wherever somebody is.
      def show_order(id)
        go_to("All Orders") unless @desk.part?(@entered) && @desk.found?(id)
        end_search(nil) unless @desk.found?(id)
        @desk.select(id)
        room("Orders").table.choose(id)
      end

      # Shows an order that somebody has just taken, where there are orders.
      def show_taken(id) = @desk.part?(@entered) ? show_order(id) : @desk.select(id)
      def room(name) = rooms.fetch(name)

      def find_orders(_sender)
        go_to_orders
        @toolbar.begin_search
      end

      # Looks for a text among all orders, as somebody does who types it into the search field.
      def look_for(text)
        go_to("All Orders")
        @toolbar.search_for(text)
      end

      # Shows every order of the part again.
      def end_search(_sender)
        room("Orders").show_rules(false)
        @toolbar.search_for("")
      end

      def find_by_rules(_sender)
        go_to_orders
        room("Orders").then { |orders| orders.show_rules(!orders.rules_shown?) }
      end

      # Marks the room that somebody is in.
      def validate_menu_item(item)
        item.state = item.title == @entered ? Step::NSControlStateValueOn : Step::NSControlStateValueOff if item.action == "goToRoom:"
        item.title = room("Orders").rules_shown? ? Named[:orders, :hide_rules] : Named[:orders, :find_by_rules] if item.action == "findByRules:"
        super
      end

      private

      def go_to_orders = @desk.part?(@entered) || go_to("All Orders")

      # The plan of the day that somebody chose, a ViewModels::PlanSheet.
      def sheet
        controller, shown = @desk.house.plan_sheet
        controller.look
        shown
      end

      def paper_text = @entered == "Week" ? sheet.text : ticket&.text

      def split
        Parts.leading_to { rooms[@entered] }.tap do |split|
          side = Step::NSSplitViewItem.sidebar_with_view_controller(sidebar)
          side.minimum_thickness = 170
          places = @office.places
          side.add_top_aligned_accessory_view_controller(Places.bar(places)) unless places.empty?
          share = @office.share
          side.add_bottom_aligned_accessory_view_controller(SharingNews.line(share, @office)) if share && Looked.at(share).news
          middle = Step::NSSplitViewItem.split_view_item_with_view_controller(floor)
          middle.minimum_thickness = 630
          middle.add_bottom_aligned_accessory_view_controller(@total.bar)
          middle.add_top_aligned_accessory_view_controller(SharingNews.banner(share, @office)) if share && Looked.at(share).news
          [side, middle, Inspector.item(inspector)].each { |item| split.add_split_view_item(item) }
        end
      end

      # Has a room give its views their places, as if it showed.
      def put_together(room)
        view = room.view
        return if view.window

        view.frame_size = @floor.view.bounds.size
        view.layout_subtree_if_needed
      end

      # The rooms, one of which shows. The sidebar takes the place of the tabs.
      def floor
        @floor = Step::NSTabViewController.new
        @floor.tab_style = Step::NSTabViewControllerTabStyleUnspecified
        rooms.each_value { |room| @floor.add_tab_view_item(Step::NSTabViewItem.tab_view_item_with_view_controller(room)) }
        @floor
      end

      # A part of the book of orders shows in the room for orders.
      def enter(name)
        @entered = @desk.memory["room"] = name
        orders = @desk.part?(name)
        @desk.find.look_in(name) if orders
        room("Orders").rule_bar.hidden = !(orders && room("Orders").rules_shown?)
        @total.bar.hidden = !orders
        @floor.selected_tab_view_item_index = rooms.keys.index(name) || 0
        window&.subtitle = Named[:rooms, name]
        @desk.catch_up
        @desk.tell(:search)
        room = rooms.fetch(orders ? "Orders" : name)
        room.respond_to?(:lists?) ? @desk.enter { |id| room.lists?(id) } : @desk.enter
        inspector.stand_beside(name)
      end
    end

    # The parts of the main window. A command that nothing answers where the keyboard is, such
    # as in the sidebar, goes to the room that shows.
    class Parts < Step::NSSplitViewController
      def self.leading_to(&room) = new.tap { |parts| parts.room = room }

      attr_writer :room

      def supplemental_target_for_action(action, sender:)
        room = @room.call
        room&.responds_to_selector(action) ? room : super
      end
    end

    # What the orders in the list come to, under them.
    class Total
      attr_reader :bar

      def initialize(desk)
        @desk = desk
        @text = Build.label("")
        @text.text_color = Step::NSColor.secondary_label_color
        @bar = Step::NSSplitViewItemAccessoryViewController.new
        bar.view = Build.fill(Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, 400, 28]), @text, margin: 6)
        desk.watch { |what| refresh if %i[orders search].include?(what) }
        refresh
      end

      private

      def refresh
        @text.string_value = @desk.found.total
      end
    end
  end
end
