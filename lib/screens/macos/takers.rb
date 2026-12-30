# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A list of orders that stands by itself: what is selected in it isn't what is selected in the
    # office.
    class TakersTable < OrderTable
      def table_view_selection_did_change(_notification) = nil

      private

      def chosen_id = chosen&.id
      def line = chosen
    end

    # The orders with cakes to bake that take an ingredient. The list shows beside the ingredient's
    # shelf until somebody clicks elsewhere. Once they drag it off, or ask for that in a menu, it
    # stays in a window until they close it.
    class Takers < Step::NSViewController
      adopt :NSPopoverDelegate

      SIZE = Step::CGSize[420, 250]

      # The id of the ingredient.
      attr_reader :id, :table

      def initialize(desk, office, id)
        super()
        @desk = desk
        @office = office
        @id = id
        @controller, @shown = desk.house.shelf
        @commands = TakerCommands.new(desk, office, self)
      end

      def load_view
        amount = Column.new("amount", Named[:pantry, :takes], 70, ->(line) { line.amount })
        @table = TakersTable.showing(@desk, [*MacOS.columns("customer", "pickup"), amount]) { @shown.takers }
        table.when_empty { @shown.nothing }
        # Somebody takes hold of the list here, since a table keeps every press of the pointer.
        head = Build.fill(Step::NSView.new, Build.note(Named[:pantry, :orders_that_take_it]), margin: 10)
        self.view = Build.fill(Step::NSView.alloc.init_with_frame(Step::CGRect[0, 0, SIZE.width, SIZE.height]), Build.column(head, table.surface, spacing: 0))
        @follow = @desk.watch { |what| refresh if %i[orders pantry].include?(what) }
        refresh
      end

      def window = (view.window if view_loaded?)
      # The selected order with its controller, or nil.
      def at_hand = table.chosen&.then { |line| @desk.house.order(line.id) }
      # Whether somebody wants to see it for as long as they don't close it.
      def kept? = !@panel.nil? || @popover&.detached? == true

      # Shows it beside a part of a view, or brings its window to the front.
      def show_beside(place, view)
        return window&.make_key_and_order_front(nil) if kept?

        load_view_if_needed
        self.preferred_content_size = SIZE
        popover = @popover ||= make_popover
        popover.show_relative_to_rect(place, of_view: view, preferred_edge: Step::NSMaxYEdge)
      end

      # Shows it in a window that stays.
      def keep
        move_into_panel unless kept?
        window&.make_key_and_order_front(nil)
        @office.remember_windows
      end

      def close
        leave
        let_go_of_popover&.close
        @panel&.close
      end

      # Somebody can drag it off. AppKit then makes the window, with the title of this controller.
      def popover_should_detach(_popover) = true
      # Somebody can ask for it again before it has faded out, and gets another one then.
      def popover_will_close(_notification) = leave
      def popover_did_close(_notification) = let_go_of_popover
      # AppKit leaves the window a child of the office's, which would take it along as somebody closes or
      # minimizes that one.
      def popover_did_detach(_popover)
        window&.parent_window&.remove_child_window(window)
        @office.remember_windows
      end

      # Whoever has the keyboard here means the order that is selected here.
      def supplemental_target_for_action(action, sender:) = TakerCommands::ANSWERS.include?(action) ? @commands : super

      # Somebody has closed it, so nothing has to follow the bakery for it.
      def leave
        follow = @follow or return
        @follow = nil
        @desk.forget(follow)
        @office.closed(self)
      end

      private

      def refresh
        @controller.look(id)
        name = @shown.name or return close
        call_it(name)
        table.refresh
      end

      def call_it(ingredient)
        self.title = ingredient
        @panel&.title = ingredient
        [table, @popover, @panel].compact.each { |one| one.accessibility_label = Named[:pantry, :orders_that_take, ingredient] }
      end

      def make_popover
        Step::NSPopover.new.tap do |popover|
          popover.behavior = Step::NSPopoverBehaviorTransient
          popover.content_view_controller = self
          popover.delegate = self
          popover.accessibility_label = table.accessibility_label
        end
      end

      # AppKit has no message that takes a popover off, so whoever asks by the menu gets a panel of the
      # app's, which looks like the window that AppKit makes.
      def move_into_panel
        load_view_if_needed
        let_go_of_popover&.close
        style = Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable | Step::NSWindowStyleMaskResizable
        @panel = panel = Step::NSPanel.alloc.init_with_content_rect(Step::CGRect[0, 0, SIZE.width, SIZE.height], style_mask: style, backing: Step::NSBackingStoreBuffered, defer: false)
        Build.outlives_closing(panel)
        view.frame_size = SIZE
        panel.content_view_controller = self
        panel.floating_panel = true
        panel.delegate = @commands
        panel.title = title.to_s
        panel.accessibility_label = table.accessibility_label
        @desk.memory.window(panel, "takers")
        step_aside(panel)
      end

      # Two of them would lie one on the other, since both have the place where somebody left one.
      def step_aside(panel)
        points = 24 * @office.takers.count { |one| one != self && one.kept? }
        panel.frame.origin.then { |origin| panel.set_frame_origin(Step::CGPoint[origin.x + points, origin.y - points]) }
      end

      # The popover has this controller, and this controller the popover, which Ruby can't see.
      def let_go_of_popover
        popover = @popover or return
        popover.delegate = nil
        popover.animates = false
        @popover = nil
        popover
      end
    end

    # What somebody can do with the order that they selected in such a list.
    class TakerCommands < OrderCommands
      ANSWERS = (FOR_AN_ORDER - %w[showFonts: showOrderPage:] + OF_A_CAKE.keys + FOR_A_PAPER + %w[undo: redo:]).freeze

      def initialize(desk, office, takers)
        super(desk, office)
        @takers = takers
      end

      def window = @takers.window
      def at_hand = @takers.at_hand
      def paper = ticket_paper
      def window_will_close(_notification) = @takers.leave

      # The window that AppKit makes of a popover asks nobody for the bakery's undo manager.
      def undo(_sender) = history.undo
      def redo(_sender) = history.redo

      def validate_menu_item(item)
        case item.action
        when "undo:"
          item.title = history.undo_menu_item_title
          history.can_undo
        when "redo:"
          item.title = history.redo_menu_item_title
          history.can_redo
        else super
        end
      end

      private

      def history = @desk.history.manager
    end
  end
end
