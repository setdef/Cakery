# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "order_rows"

module Bakery
  module IOS
    # What comes next today, for whoever is at the counter or in the kitchen.
    class Today < C::UICollectionViewController
      include ListScreen
      include OrderList

      # In points, more than a bar is high that has the title beside its buttons, and less than one with
      # the large title under them.
      ONE_LINE = 60

      def view_did_load
        super
        self.title = Named[:baking, :today]
        @controller, @shown = counter.house.today
        swipes.rows = OrderRows.new(collection_view, actions, acts: true)
        Kit.follow_text_size(self, :show_again)
        Looking.pullable(collection_view, counter.share, self)
        @together = counter.keeping&.together(counter)
        navigation_item.left_bar_button_items = [Kit.bar_button(Named[:baking, :your_bakery], "gearshape", &Kit.leading(counter, :set_up)), *@together&.button, *oven_button]
        refresh
      end

      def refresh(what = :orders)
        return unless %i[orders sharing].include?(what)

        @controller.look
        navigation_item.subtitle = @shown.note
        look_who_is_there
        swipes.rows.show(@shown.steps)
        show_instead(@shown.nothing&.then { |nothing| page_for(nothing) })
        navigation_item.right_bar_button_items = [changing(Kit.bar_button(Named[:baking, :new_order], "plus", &Kit.leading(counter, :new_order))), undo_button]
      end

      # The bar gets lower as somebody scrolls, until the title is between its buttons.
      def view_safe_area_insets_did_change
        super
        look_who_is_there unless room? == @room
      end

      # The views in the screen have the new size a moment later than the screen.
      def show_again = C.on_main_async { refresh }

      private

      # Beside an open order, the bar there has the button.
      def look_who_is_there
        beside = split_view_controller
        @room = room?
        @together&.look(@room && (beside.nil? || beside.collapsed?))
        beside&.look
      end

      # Whether the bar has room for one button more. Held upright, an iPhone would cut off the title that
      # is between them, or leave it out.
      def room?
        bar = navigation_controller&.navigation_bar
        bar.nil? || trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact || bar.frame.size.height > ONE_LINE
      end

      # An iPhone has the glance above the tabs only while something bakes, and not sideways. An iPad always
      # has that, and no room for another button beside the title.
      def oven_button = (Kit.bar_button(Named[:baking, :oven], "oven", &Kit.leading(counter, :oven)) unless Kit.pad?)

      def page_for(nothing)
        Kit.unavailable(nothing, symbol: nothing.acts.empty? ? "checkmark.circle" : "birthday.cake") { |act| counter.tabs.go_on(act) }
      end
    end
  end
end
