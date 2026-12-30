# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "shelf_screen"
require_relative "takers_screen"

module Bakery
  module IOS
    # What is on the shelves, with what runs low first.
    class PantryScreen < C::UITableViewController
      include ListScreen

      def self.for(counter) = alloc.init_with_style(C::UITableViewStyleInsetGrouped).tap { |screen| screen.counter = counter }

      def view_did_load
        super
        self.title = Named[:pantry, :pantry]
        @controller, @shown = counter.house.pantry
        @shelves = Shelves.new(@shown, self)
        table_view.data_source = @shelves
        table_view.delegate = @shelves
        refresh
      end

      def refresh(what = :pantry)
        return if what == :oven

        navigation_item.right_bar_button_items = [undo_button]
        @controller.look
        table_view.reload_data
        show_instead(@shown.nothing&.then { |nothing| Kit.unavailable(nothing, symbol: "cabinet") { |act| counter.tabs.go_on(act) } })
      end

      # Where there is room, shows the shelf beside the list. Otherwise it opens the sheet
      # for what came in, what somebody counted, and what was lost. Whoever may only look reads the
      # shelf either way.
      def open(shelf)
        beside = split_view_controller
        return beside.open(ShelfScreen.for(counter, shelf.id)) if beside && !(beside.collapsed? && counter.at_work.may_change)

        counter.tabs.write_down(shelf.id)
      end

      # What holding a shelf offers. Somebody who runs short of it needs the orders, also who may only look.
      def menu_for(shelf) = Kit.menu("", [Kit.action(Named[:pantry, :orders_that_take_it], "list.bullet", &showing_takers(shelf.id))])

      # Beside the list, where there is room.
      def show_takers(key) = split_view_controller.open(counter.tabs.takers(key))

      # Made here, since UIKit keeps the menu with the block of its action.
      def showing_takers(key) = ->(_action) { show_takers(key) }

    end

    # The rows of the pantry, by where each ingredient is kept.
    class Shelves < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      # `shown` is the ViewModels::PantryList.
      def initialize(shown, screen)
        super()
        @shown = shown
        @screen = screen
      end

      def number_of_sections_in_table_view(_table)
        @sections = @shown.sections.to_h
        @sections.size
      end

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil, did_select_row_at_index_path: nil,
                     context_menu_configuration_for_row_at_index_path: nil, point: nil)
        return @sections.values[number_of_rows_in_section].size if number_of_rows_in_section
        return row(shelf(cell_for_row_at_index_path)) if cell_for_row_at_index_path
        return @sections.keys[title_for_header_in_section] if title_for_header_in_section
        return holding(@screen.menu_for(shelf(context_menu_configuration_for_row_at_index_path))) if context_menu_configuration_for_row_at_index_path

        table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
        @screen.open(shelf(did_select_row_at_index_path))
      end

      private

      def holding(menu) = C::UIContextMenuConfiguration.configuration_with_identifier(nil, preview_provider: nil) { |_suggested| menu }

      def shelf(path) = @sections.values[path.section][path.row]

      def row(shelf)
        content = C::UIListContentConfiguration.value_cell_configuration
        content.text = shelf.name
        content.secondary_text = shelf.amounts
        if shelf.low
          content.image = Kit.symbol("exclamationmark.triangle.fill")
          content.image_properties.tint_color = C::UIColor.system_orange_color
        end
        cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.content_configuration = content
        cell.accessory_type = C::UITableViewCellAccessoryDisclosureIndicator
        cell
      end
    end
  end
end
