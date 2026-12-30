# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "customer_fields"
require_relative "draft_sheet"
require_relative "screen"

module Bakery
  module IOS
    # What the bakery knows of a customer, and all of their orders.
    class CustomerScreen < C::UITableViewController
      include Screen

      attr_accessor :actions, :id

      def self.for(counter, actions, id)
        alloc.init_with_style(C::UITableViewStyleInsetGrouped).tap do |screen|
          screen.counter = counter
          screen.actions = actions
          screen.id = id
        end
      end

      def view_did_load
        super
        navigation_item.large_title_display_mode = C::UINavigationItemLargeTitleDisplayModeNever
        table_view.cell_layout_margins_follow_readable_width = true
        table_view.register_class(C::UITableViewCell, for_cell_reuse_identifier: "row")
        @controller, @shown = counter.house.customer
        @facts = CustomerFacts.new { |order| open(order) }
        table_view.data_source = @facts
        table_view.delegate = @facts
        Looking.pullable(table_view, counter.share, self)
        refresh
      end

      def refresh(what = :orders)
        return unless what == :orders

        @controller.look(id)
        self.title = @shown.name or return leave
        @facts.show(@shown.facts, @shown.orders)
        navigation_item.right_bar_button_items = [changing(Kit.bar_button(Named[:customers, :edit], "pencil", &CustomerScreen.editing(actions, id))), changing(more_button), undo_button]
        table_view.reload_data
      end

      # The order goes on top, so that going back leads to the customer.
      def open(order) = navigation_controller.push_view_controller(OrderScreen.for(counter, actions, order), animated: true)

      # Made here, since a block holds whatever made it.
      def self.editing(actions, id) = ->(_action) { actions.edit_customer(id) }

      def self.menu(actions, id)
        Kit.menu("", [Kit.action(Named[:customers, :new_order], "plus") { actions.order_for(id) },
                      Kit.action(Named[:customers, :forget_customer], "person.crop.circle.badge.xmark", destructive: true) { actions.forget_customer(id) }])
      end

      private

      def more_button
        button = C::UIBarButtonItem.alloc.init_with_image(Kit.symbol("ellipsis"), style: C::UIBarButtonItemStylePlain, target: nil, action: nil)
        button.accessibility_label = Named[:customers, :more]
        button.menu = CustomerScreen.menu(actions, id)
        button
      end
    end

    # The rows for a customer.
    class CustomerFacts < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      # The block gets the id of the order that somebody taps.
      def initialize(&open)
        super()
        @open = open
        @facts = []
        @orders = []
      end

      def show(facts, orders)
        @facts = facts.to_a
        @orders = orders
      end

      def number_of_sections_in_table_view(_table) = 2

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil, should_highlight_row_at_index_path: nil, did_select_row_at_index_path: nil)
        return [@facts, @orders].fetch(number_of_rows_in_section).size if number_of_rows_in_section
        return [nil, (Named[:customers, :orders] if @orders.any?)].fetch(title_for_header_in_section) if title_for_header_in_section
        return should_highlight_row_at_index_path.section == 1 if should_highlight_row_at_index_path
        return row(table, cell_for_row_at_index_path) if cell_for_row_at_index_path

        table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
        @open.call(@orders.fetch(did_select_row_at_index_path.row).id)
      end

      private

      def row(table, path)
        cell = table.dequeue_reusable_cell_with_identifier("row", for_index_path: path)
        cell.content_configuration = path.section.zero? ? fact(*@facts.fetch(path.row)) : order(@orders.fetch(path.row))
        cell.accessory_type = path.section.zero? ? C::UITableViewCellAccessoryNone : C::UITableViewCellAccessoryDisclosureIndicator
        cell
      end

      def fact(name, words)
        C::UIListContentConfiguration.value_cell_configuration.tap do |content|
          content.text = name
          content.secondary_text = words
        end
      end

      def order(line)
        C::UIListContentConfiguration.subtitle_cell_configuration.tap do |content|
          content.text = line.pickup
          content.secondary_text = "#{line.cake}\n#{line.stage}, #{line.price}"
        end
      end
    end
  end
end
