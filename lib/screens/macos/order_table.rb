# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The columns that several tables have.
    COLUMNS = [
      Column.new("customer", Named[:orders, :customer], 140, ->(line) { line.customer }, 112), Column.new("pickup", Named[:orders, :pickup], 160, ->(line) { line.pickup }, 152),
      Column.new("cake", Named[:orders, :cake], 190, ->(line) { line.cake }, 84), Column.new("stage", Named[:orders, :stage], 80, ->(line) { line.stage }, 74),
      Column.new("price", Named[:orders, :price], 50, ->(line) { line.price }, 46), Column.new("paid", Named[:orders, :paid], 40, ->(line) { line.paid? ? "✓" : "" }, 34)
    ].to_h { |column| [column.name, column] }.freeze

    # The columns of those names.
    def self.columns(*names) = names.map { |name| COLUMNS.fetch(name) }

    # A table of orders, the same wherever orders show: the one that is selected is so
    # everywhere, and each can be dragged.
    class OrderTable < ThingTable
      adopt :NSUserInterfaceValidations

      # The block gives the rows of the orders to show.
      def self.showing(desk, columns, &) = new.tap { |table| table.set_up_orders(desk, columns, &) }

      def set_up_orders(desk, columns, &)
        @desk = desk
        set_up(columns, opens: "openOrder:", menu: Menus.context(Menus.presenter.order), &)
        set_dragging_source_operation_mask(Step::NSDragOperationCopy | Step::NSDragOperationMove, for_local: true)
        set_dragging_source_operation_mask(Step::NSDragOperationCopy, for_local: false)
      end

      # Has a click on a header sort the orders that somebody looks for.
      def make_sortable
        table_columns.to_a.each { |column| column.sort_descriptor_prototype = Step::NSSortDescriptor.sort_descriptor_with_key(column.identifier, ascending: true) if @desk.found.sorts.include?(column.identifier) }
        self
      end

      # Sorts the orders by the column that has a mark.
      def sort_as_shown = sort

      # Takes an order that somebody drops on it and that the first block says yes to, by its
      # id, which the other block then gets.
      def when_dropped(takes, &dropped)
        @takes = takes
        @dropped = dropped
        register_for_dragged_types([Carrying::ORDER])
      end

      def table_view(table, row: nil, validate_drop: nil, accept_drop: nil, proposed_row: nil, proposed_drop_operation: nil, drop_operation: nil, **others)
        return Carrying.order(validate_drop)&.then { |id| @takes&.call(id) } ? drop_anywhere : Step::NSDragOperationNone if validate_drop
        return @dropped.call(Carrying.order(accept_drop)) || true if accept_drop

        super(table, row:, **others)
      end

      # Edit > Copy takes the order along as a text.
      def copy(_sender) = line&.then { |line| Step::NSPasteboard.general_pasteboard.then { |board| board.clear_contents && board.write_objects([Carrying.pick_up(line)]) } }

      # A table says no to a command that it doesn't have by itself.
      def validate_user_interface_item(item) = item.action == "copy:" ? !line.nil? : super

      def table_view_selection_did_change(_notification)
        @desk.select(chosen&.id) unless @refreshing
      end

      private

      def chosen_id = @desk.selected
      # What Edit > Copy takes along.
      def line = @desk.order&.line
      def takes_drops? = !@takes.nil?

      # The order goes on the table as a whole, and not between two rows.
      def drop_anywhere
        set_drop_row(-1, drop_operation: Step::NSTableViewDropOn)
        Step::NSDragOperationMove
      end

      def pick_up(line) = Carrying.pick_up(line)

      # A click on a column's header.
      def sort
        chosen = sort_descriptors.first_object or return
        @desk.find.sort_by(chosen.key, descending: !chosen.ascending)
        @desk.tell(:search)
      end
    end
  end
end
