# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "customer_screen"

module Bakery
  module IOS
    # Who has ordered here, to look up by a name, a phone, or an allergy.
    class Customers < C::UITableViewController
      include ListScreen

      adopt :UISearchResultsUpdating

      attr_accessor :actions

      def self.for(counter, actions)
        alloc.init_with_style(C::UITableViewStylePlain).tap do |screen|
          screen.counter = counter
          screen.actions = actions
        end
      end

      def view_did_load
        super
        self.title = Named[:customers, :customers]
        table_view.keyboard_dismiss_mode = C::UIScrollViewKeyboardDismissModeOnDrag
        table_view.register_class(C::UITableViewCell, for_cell_reuse_identifier: "customer")
        @controller, @shown = counter.house.customers
        @rows = CustomerList.new { |id| open(id) }
        table_view.data_source = @rows
        table_view.delegate = @rows
        navigation_item.search_controller = search
        navigation_item.preferred_search_bar_placement = C::UINavigationItemSearchBarPlacementStacked
        navigation_item.hides_search_bar_when_scrolling = false
        self.defines_presentation_context = true
        refresh
      end

      def refresh(what = :orders)
        return unless what == :orders

        @controller.look(@typed.to_s)
        @rows.lines = @shown.rows
        table_view.reload_data
        nobody = @rows.lines.empty?
        self.content_unavailable_configuration = (C::UIContentUnavailableConfiguration.search_configuration if nobody && searching?)
        nothing = @shown.nothing unless searching?
        show_instead(nothing && Kit.unavailable(nothing, symbol: "person.2") { |act| counter.tabs.go_on(act) })
      end

      def update_search_results_for_search_controller(search)
        typed = search.search_bar.text.to_s
        return if typed == @typed.to_s

        @typed = typed
        refresh
      end

      def open(id) = split_view_controller.open(CustomerScreen.for(counter, actions, id))

      private

      # iOS has words for a search that finds nothing.
      def searching? = !@typed.to_s.strip.empty?

      def search
        search = C::UISearchController.alloc.init_with_search_results_controller(nil)
        search.search_results_updater = self
        search.obscures_background_during_presentation = false
        search.search_bar.placeholder = Named[:customers, :name_phone_or_allergy]
        search.search_bar.autocorrection_type = C::UITextAutocorrectionTypeNo
        search
      end
    end

    # The rows of the list, made as somebody gets to see them.
    class CustomerList < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      attr_accessor :lines

      # The block gets the id of the customer that somebody taps.
      def initialize(&open)
        super()
        @open = open
        @lines = []
      end

      # The methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, did_select_row_at_index_path: nil)
        return lines.size if number_of_rows_in_section

        if did_select_row_at_index_path
          table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
          return @open.call(lines.fetch(did_select_row_at_index_path.row).id)
        end
        cell = table.dequeue_reusable_cell_with_identifier("customer", for_index_path: cell_for_row_at_index_path)
        line = lines.fetch(cell_for_row_at_index_path.row)
        content = C::UIListContentConfiguration.subtitle_cell_configuration
        content.text = line.name
        content.secondary_text = line.summary
        cell.content_configuration = content
        cell.accessory_type = C::UITableViewCellAccessoryDisclosureIndicator
        cell
      end
    end
  end
end
