# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "order_rows"
require_relative "order_screen"
require_relative "screen"

module Bakery
  module IOS
    # The orders with cakes to bake that take an ingredient, for whoever runs short of it. A row is an
    # order as in every list, and says how much it takes. An order opens on top of the list, so that
    # going back leads to the next one, also in the sheet of a shelf.
    class TakersScreen < C::UICollectionViewController
      include ListScreen
      include OrderList

      # The key of the ingredient.
      attr_accessor :key

      def self.for(counter, actions, key) = super(counter, actions).tap { |list| list.key = key }

      def view_did_load
        super
        navigation_item.large_title_display_mode = C::UINavigationItemLargeTitleDisplayModeNever
        @controller, @shown = counter.house.shelf
        @takes = {}
        swipes.rows = OrderRows.new(collection_view, actions, opens: C::WeakRef.new(self), notes: @takes)
        Kit.follow_text_size(self, :show_again)
        refresh
      end

      def refresh(what = :orders)
        return unless %i[orders pantry].include?(what)

        @controller.look(key)
        self.title = @shown.name or return leave
        lines = @shown.takers
        @takes.replace(lines.to_h { |line| [line.id, line.takes] })
        swipes.rows.show(lines.empty? ? {} : { Named[:pantry, :orders_that_take_it] => lines })
        show_instead(@shown.nothing&.then { |nothing| Kit.unavailable(nothing, symbol: "checkmark.circle") })
        navigation_item.right_bar_button_items = [undo_button]
      end

      # The views in the screen have the new size a moment later than the screen.
      def show_again = C.on_main_async { refresh }

      def open(number) = navigation_controller.push_view_controller(OrderScreen.for(counter, actions, number), animated: true)
    end
  end
end
