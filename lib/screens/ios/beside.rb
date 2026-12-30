# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # A list beside what somebody opened from it, such as an order, where there is room, as
    # on an iPad. An iPhone goes from the list to that and back.
    class Beside < C::UISplitViewController
      adopt :UISplitViewControllerDelegate

      # The screen for the room beside the list while nothing is open. It is kept here, since UIKit
      # can have it and show it only much later, as in a tab that nobody has gone to yet.
      attr_accessor :nothing

      # A Together for the bar over the room beside the list, or nil. The bar over the list has no room
      # for its button, and would lose its title in large text (iPadOS 27.2.1).
      attr_accessor :together

      # `nothing` has the symbol, the title, and the words for the room beside the list
      # before somebody opens anything.
      def self.for(list, nothing = ["birthday.cake", Named[:orders, :no_order_open], Named[:orders, :choose_an_order_from_the_list]], together: nil)
        alloc.init_with_style(C::UISplitViewControllerStyleDoubleColumn).tap do |beside|
          beside.preferred_display_mode = C::UISplitViewControllerDisplayModeOneBesideSecondary
          # A row has a picture, a name, and a button beside each other.
          beside.minimum_primary_column_width = 380.0
          beside.preferred_primary_column_width = 400.0
          beside.maximum_primary_column_width = 440.0
          beside.preferred_split_behavior = C::UISplitViewControllerSplitBehaviorTile
          beside.set_view_controller(Kit.navigation(list), for_column: C::UISplitViewControllerColumnPrimary)
          beside.nothing = NothingOpen.for(*nothing)
          beside.set_view_controller(beside.nothing, for_column: C::UISplitViewControllerColumnSecondary)
          beside.delegate = beside
          beside.together = together
          beside.give_button(beside.nothing)
        end
      end

      # Puts the button over the screen that is beside the list now. An item is in one bar at a time.
      def give_button(screen)
        @has_button&.navigation_item&.left_bar_button_item = nil
        @has_button = screen
        @button ||= together&.button
        screen.navigation_item.left_bar_button_item = @button unless collapsed?
      end

      # Shows who else is in the bakery now.
      def look = together&.look(!collapsed?)

      # In a narrow window, the bar over the list has the button, and this one the way back.
      def split_view_controller_did_collapse(_split) = change_bars
      def split_view_controller_did_expand(_split) = change_bars

      def open(screen)
        # A screen that is pushed onto the list of a narrow window is gone once the window
        # is wide again, so it goes into its column either way.
        give_button(screen)
        set_view_controller(screen, for_column: C::UISplitViewControllerColumnSecondary)
        show_column(C::UISplitViewControllerColumnSecondary) if collapsed?
      end

      # Goes back to the list, or shows beside it that nothing is open.
      def close
        give_button(nothing)
        set_view_controller(nothing, for_column: C::UISplitViewControllerColumnSecondary)
        show_column(C::UISplitViewControllerColumnPrimary) if collapsed?
      end

      # Lets go of both screens, once another bakery has others in their place. UIKit can go on having
      # this, by its tab, and then loads the view of whatever is still in it.
      def let_go
        self.delegate = self.together = @button = nil
        @has_button&.navigation_item&.left_bar_button_item = nil
        @has_button = nil
        [C::UISplitViewControllerColumnSecondary, C::UISplitViewControllerColumnPrimary].each { |column| set_view_controller(nil, for_column: column) }
        self.nothing = nil
      end

      # The screen that somebody has open from the list, or the list's or the empty one where
      # nothing is. A narrow window has it on top of the list, in a navigation controller.
      def open_screen
        return view_controller_for_column(C::UISplitViewControllerColumnSecondary) unless collapsed?

        top = view_controller_for_column(C::UISplitViewControllerColumnPrimary).top_view_controller
        top.is_a?(C::UINavigationController) ? top.top_view_controller : top
      end

      def change_bars
        give_button(@has_button) if @has_button
        list = view_controller_for_column(C::UISplitViewControllerColumnPrimary)&.view_controllers&.first_object
        # On an iPhone, UIKit collapses this before the list has its view, which shows all of it as it loads.
        list.refresh(:sharing) if list&.view_loaded?
      end

      # A window that gets narrow keeps what somebody has open, and an iPhone starts with the
      # list.
      def split_view_controller(_split, top_column_for_collapsing_to_proposed_top_column:)
        view_controller_for_column(C::UISplitViewControllerColumnSecondary).is_a?(NothingOpen) ? C::UISplitViewControllerColumnPrimary : C::UISplitViewControllerColumnSecondary
      end
    end

    # What is beside a list until somebody opens an order.
    class NothingOpen < C::UIViewController
      attr_accessor :words

      def self.for(*words) = new.tap { |nothing| nothing.words = words }

      def view_did_load
        super
        symbol, title, text = words
        nothing = C::UIContentUnavailableConfiguration.empty_configuration
        nothing.image = Kit.symbol(symbol)
        nothing.text = title
        nothing.secondary_text = text
        self.content_unavailable_configuration = nothing
      end
    end
  end
end
