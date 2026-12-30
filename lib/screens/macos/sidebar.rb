# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A part of the office, with its symbol before it and a number at its end.
    class PlaceCell < Step::NSTableCellView
      # Every change to the bakery has each of them counted anew, and few of the numbers change.
      def show(name, symbol, count, spoken)
        return if @shown == [name, symbol, count, spoken]

        @shown = [name, symbol, count, spoken]
        set_up unless text_field
        text_field.string_value = name
        image_view.image = Build.symbol(symbol, name)
        @count.string_value = count.zero? ? "" : count.to_s
        @count.accessibility_label = spoken
      end

      private

      def set_up
        self.image_view = Step::NSImageView.new
        self.text_field = Build.label("")
        @count = Build.label("")
        @count.text_color = Step::NSColor.secondary_label_color
        Build.fill(self, Build.row(image_view, text_field, Build.space, @count, spacing: 6), margin: 2)
      end
    end

    # The parts of the office. An order can be dragged onto the oven.
    class Sidebar < Step::NSViewController
      adopt :NSOutlineViewDataSource, :NSOutlineViewDelegate

      # The rows, under their headings, each with its symbol.
      SECTIONS = {
        "Orders" => { "Today" => "sun.max", "This Week" => "calendar", "Unpaid" => "dollarsign.circle", "All Orders" => "tray.full", "Canceled" => "xmark.circle", "By Date" => "calendar.badge.clock", "Customers" => "person.2" },
        "Kitchen" => { "Week" => "chart.bar", "Oven" => "oven", "Pantry" => "cabinet", "Recipes" => "book" },
        "Ideas" => { "Showpieces" => "birthday.cake" }
      }.freeze

      ROOMS = SECTIONS.values.flat_map(&:keys).freeze

      attr_reader :outline

      # The block hears which row somebody chose.
      def initialize(desk, office, &chosen)
        @desk = desk
        @office = office
        @chosen = chosen
        # The cell of each part, by its name. There are few, and each keeps its place.
        @cells = Hash.new { |cells, name| cells[name] = PlaceCell.new }
        super()
      end

      def load_view
        @outline = Step::NSOutlineView.new
        column = Step::NSTableColumn.alloc.init_with_identifier("place")
        outline.add_table_column(column)
        outline.outline_table_column = column
        outline.header_view = nil
        outline.style = Step::NSTableViewStyleSourceList
        outline.floats_group_rows = false
        outline.data_source = self
        outline.delegate = self
        outline.register_for_dragged_types([Carrying::ORDER, Carrying::CAKE])
        outline.accessibility_label = Named[:rooms, :parts_of_the_office]
        outline.reload_data
        outline.expand_item(nil, expand_children: true)
        self.view = Build.scroll(outline)
        @desk.watch { |what| recount if %i[orders pantry].include?(what) }
      end

      def choose(name)
        row = outline.row_for_item(name)
        outline.select_row_indexes(Step::NSIndexSet.index_set_with_index(row), by_extending_selection: false) unless row.negative?
      end

      def outline_view(outline, number_of_children_of_item: :none, child: nil, of_item: nil, is_item_expandable: nil, view_for_table_column: nil, item: nil, is_group_item: nil,
                       should_select_item: nil, validate_drop: nil, proposed_item: nil, proposed_child_index: nil, accept_drop: nil, child_index: nil)
        return children(number_of_children_of_item).size unless number_of_children_of_item == :none
        return children(of_item).fetch(child) if child
        return SECTIONS.key?(is_item_expandable) if is_item_expandable
        return SECTIONS.key?(is_group_item) if is_group_item
        return !SECTIONS.key?(should_select_item) if should_select_item
        return drop_on(proposed_item, validate_drop) if validate_drop
        return drop(accept_drop) if accept_drop

        cell(outline, item)
      end

      def outline_view_selection_did_change(_notification)
        name = outline.item_at_row(outline.selected_row)
        @chosen.call(name) if name
      end

      private

      def children(item) = item ? SECTIONS.fetch(item).keys : SECTIONS.keys

      # The rows keep their places, so that whoever has the keyboard there stays where they are.
      def recount = @cells.each_key { |name| fill(name) }

      def cell(outline, item)
        return Build.cell(outline, "heading", Named[:rooms, item]) if SECTIONS.key?(item)

        fill(item)
        @cells[item]
      end

      def fill(name)
        number, words = count(name)
        @cells[name].show(Named[:rooms, name], SECTIONS.values.reduce(:merge).fetch(name), number, words)
      end

      # How many orders are in a part of the book, or shelves are running low, and that in words.
      def count(name)
        return @desk.found.parts.fetch(name).then { |badge| [badge.count, badge.words] } if @desk.part?(name)

        name == "Pantry" ? low_shelves : [0, ""]
      end

      def low_shelves
        controller, shown = @low_shelves ||= @desk.house.low_shelves
        controller.look
        [shown.count, shown.words]
      end

      def baking
        controller, shown = @baking ||= @desk.house.baking
        controller.look
        shown
      end

      # An order goes onto the oven, and a cake into the book of orders.
      def drop_on(item, dragging)
        return Step::NSDragOperationMove if item == "Oven" && Carrying.order(dragging)&.then { |id| baking.takes.include?(id) }
        return Step::NSDragOperationCopy if @desk.part?(item) && @desk.allows?("newOrder:") && Carrying.cake(dragging)

        Step::NSDragOperationNone
      end

      def drop(dragging)
        Carrying.cake(dragging)&.then { |id| @office.order_showpiece(id) }
        Carrying.order(dragging)&.then { |id| @office.put_in(id) }
        true
      end
    end
  end
end
