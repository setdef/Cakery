# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "order_screen"

module Bakery
  module IOS
    # One shelf, beside the pantry where there is room: what it has, what it has room for,
    # which orders will take from it, and a button to write down what happened.
    class ShelfScreen < C::UITableViewController
      include Screen

      attr_accessor :key

      def self.for(counter, key)
        alloc.init_with_style(C::UITableViewStyleInsetGrouped).tap do |screen|
          screen.counter = counter
          screen.key = key
        end
      end

      def view_did_load
        super
        navigation_item.large_title_display_mode = C::UINavigationItemLargeTitleDisplayModeNever
        @controller, @shown = counter.house.shelf
        @facts = ShelfFacts.new(@shown, counter, C::WeakRef.new(self))
        table_view.data_source = @facts
        table_view.delegate = @facts
        table_view.cell_layout_margins_follow_readable_width = true
        refresh
      end

      def refresh(what = :pantry)
        return if what == :oven

        @controller.look(key)
        about = @shown.about or return leave
        self.title = about.title
        navigation_item.right_bar_button_items = [undo_button]
        table_view.reload_data
      end

      def write_down = counter.tabs.write_down(key)

      # One of the orders that take from it, on top, so that going back leads to the others.
      def open(number) = navigation_controller.push_view_controller(OrderScreen.for(counter, counter.tabs.actions, number), animated: true)
    end

    # The rows of a shelf. `screen` is a weak reference, since the block of the button in them holds this.
    class ShelfFacts < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      # `shown` is the ViewModels::ShelfPage, and `counter` knows why somebody can't write down what happened.
      def initialize(shown, counter, screen)
        super()
        @shown = shown
        @counter = counter
        @screen = screen
      end

      # UIKit asks this first as it reads the rows, and for each of them after that.
      def number_of_sections_in_table_view(_table)
        @sections = nil
        sections.size
      end

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil, should_highlight_row_at_index_path: nil, did_select_row_at_index_path: nil)
        return sections.values[number_of_rows_in_section].size if number_of_rows_in_section
        return sections.keys[title_for_header_in_section] if title_for_header_in_section
        return !taker(should_highlight_row_at_index_path).nil? if should_highlight_row_at_index_path
        return sections.values[cell_for_row_at_index_path.section][cell_for_row_at_index_path.row].call if cell_for_row_at_index_path

        table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
        taker(did_select_row_at_index_path)&.then { |line| @screen.open(line.id) }
      end

      private

      # The order of a row, or nil for a row that says something else.
      def taker(path) = (@shown.takers[path.row] if path.section == 1)

      def sections = @sections ||= find_sections

      def find_sections
        about = @shown.about or return {}
        { "" => [*about.facts.map { |name, value| fact(name, value) }, last_row], Named[:pantry, :orders_that_take_it] => taking }
      end

      # A row for each order that takes from the shelf, which leads to it, or one that says there is none.
      def taking
        nothing = @shown.nothing
        return [fact(nothing.text, "")] if nothing

        @shown.takers.map { |line| leading(line.in_words) }
      end

      def leading(words)
        row = fact(words, "")
        lambda do
          row.call.tap do |made|
            made.accessory_type = C::UITableViewCellAccessoryDisclosureIndicator
            made.selection_style = C::UITableViewCellSelectionStyleDefault
          end
        end
      end

      def cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)

      def fact(name, value)
        lambda do
          content = C::UIListContentConfiguration.value_cell_configuration
          content.text = name
          content.secondary_text = value
          cell.tap do |row|
            row.content_configuration = content
            row.selection_style = C::UITableViewCellSelectionStyleNone
          end
        end
      end

      # The button to write down what happened, or why somebody can't.
      def last_row
        why_not = @counter.at_work.why_not or return -> { button }
        fact(why_not, "")
      end

      # Made here, where the button isn't, since UIKit has the block as long as that.
      def writing_down = ->(_action) { @screen.write_down }

      def button
        look = C::UIButtonConfiguration.filled_button_configuration
        look.title = Named[:pantry, :came_in_counted_or_lost]
        look.button_size = C::UIButtonConfigurationSizeLarge
        look.corner_style = C::UIButtonConfigurationCornerStyleCapsule
        button = C::UIButton.button_with_configuration(look, primary_action: nil)
        Kit.on_change(button, C::UIControlEventPrimaryActionTriggered, &writing_down)
        cell.tap { |row| Kit.fill(row.content_view, button, row.content_view.layout_margins_guide) }
      end
    end
  end
end
