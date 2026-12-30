# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "customers"
require_relative "screen"
require_relative "order_rows"

module Bakery
  module IOS
    # Every order in the book, by a customer, a message, a flavor, or its number.
    class Search < C::UICollectionViewController
      include ListScreen
      include OrderList

      adopt :UISearchResultsUpdating, :UISearchBarDelegate

      # Who ordered, for whoever knows a name and not a cake.
      def self.customers(counter, actions) = ->(_action) { counter.tabs.show_customers(actions) }

      def view_did_load
        super
        self.title = Named[:orders, :search]
        @controller, @shown = counter.house.order_search
        @controller.look
        swipes.rows = OrderRows.new(collection_view, actions)
        navigation_item.left_bar_button_item = Kit.bar_button(Named[:orders, :customers], "person.2", &Search.customers(counter, actions))
        collection_view.keyboard_dismiss_mode = C::UIScrollViewKeyboardDismissModeOnDrag
        navigation_item.search_controller = search_controller_for_orders
        self.defines_presentation_context = true
        Kit.follow_text_size(self, :show_again)
        Looking.pullable(collection_view, counter.share, self)
        show_found
      end

      def refresh(what = :orders)
        return unless what == :orders

        @controller.look
        show_found
      end

      def show_found
        navigation_item.subtitle = @shown.note
        swipes.rows.show(@shown.days, moving: false)
        nothing = @shown.nothing
        # iOS has words for a search that finds nothing.
        searched = nothing&.acts&.include?(:end_search)
        self.content_unavailable_configuration = (C::UIContentUnavailableConfiguration.search_configuration if searched)
        show_instead(nothing && !searched ? Kit.unavailable(nothing) { |act| counter.tabs.go_on(act) } : nil)
      end

      # Looks among all orders for words that somebody typed elsewhere.
      def look_for(words)
        load_view_if_needed
        bar = navigation_item.search_controller.search_bar
        # UIKit tells of each change of the bar at once, and each would look through years of orders.
        @setting = true
        bar.search_text_field.tokens = []
        bar.text = words
        bar.selected_scope_button_index = @shown.parts.index("All Orders")
        @setting = false
        look("All Orders", words, [])
      end

      # The views in the screen have the new size a moment later than the screen.
      def show_again = C.on_main_async { refresh }

      # A flavor that somebody chooses from the suggestions becomes a token in the field.
      def update_search_results_for_search_controller(search, selecting_search_suggestion: nil)
        field = search.search_bar.search_text_field
        add_token(field, selecting_search_suggestion.localized_suggestion) if selecting_search_suggestion
        look(@shown.part, field.text.to_s, field.tokens.map { |token| token.represented_object.to_s })
      end

      def search_bar(_bar, selected_scope_button_index_did_change:)
        look(@shown.parts.fetch(selected_scope_button_index_did_change), *@sought.to_a.last(2))
      end

      private

      # Looks in a part of the book for a text and some flavors, unless that is what shows already.
      def look(part, text = "", flavors = [])
        return if @setting || @sought == [part, text, flavors]

        @sought = [part, text, flavors]
        @controller.look_for(part, text, flavors)
        suggest(navigation_item.search_controller)
        show_found
      end

      def search_controller_for_orders
        search = C::UISearchController.alloc.init_with_search_results_controller(nil)
        search.search_results_updater = self
        search.obscures_background_during_presentation = false
        bar = search.search_bar
        bar.placeholder = @shown.hint
        bar.scope_button_titles = @shown.parts
        bar.selected_scope_button_index = @shown.parts.index(@shown.part)
        bar.delegate = self
        search
      end

      # The flavors that begin as somebody typed.
      def suggest(search)
        search.search_suggestions = @shown.completing.map { |flavor| C::UISearchSuggestionItem.suggestion_with_localized_suggestion(flavor) }
      end

      def add_token(field, flavor)
        token = C::UISearchToken.token_with_icon(Kit.symbol("birthday.cake"), text: flavor)
        token.represented_object = flavor
        field.text = ""
        field.insert_token(token, at_index: field.tokens.count)
      end
    end
  end
end
