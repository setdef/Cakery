# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Return opens the order that somebody got to, as it does in every list.
    class DateColumns < Step::NSBrowser
      def key_down(event) = event.characters == "\r" ? Step::NSApplication.shared_application.send_action("openOrder:", to: nil, from: self) : super
    end

    # The orders of years, to go through by their pickup: a column for the years, one for the
    # months of the year that somebody chose, and so on to an order.
    class DatesRoom < Step::NSViewController
      adopt :NSBrowserDelegate

      attr_reader :columns

      def initialize(desk)
        @desk = desk
        @controller, @shown = desk.house.dates
        super()
      end

      def load_view
        @columns = DateColumns.new
        columns.delegate = self
        columns.titled = false
        columns.column_resizing_type = Step::NSBrowserUserColumnResizing
        columns.min_column_width = 100
        columns.set_default_column_width(170)
        columns.allows_empty_selection = true
        columns.accessibility_label = Named[:orders, :orders_by_date]
        columns.target = self
        columns.action = :choose
        columns.double_action = "openOrder:"
        columns.menu = Menus.context(Menus.presenter.order)
        @nothing = Nothing.new
        self.view = Build.center(Build.fill(Step::NSView.new, columns), @nothing.view)
        @lines = {}
        say_nothing
        columns.load_column_zero
        name_lists
        @desk.watch_from(self) { |what| refresh if what == :orders }
      end

      # Selects the order that somebody got to.
      def choose(_sender) = @desk.select(chosen)
      def lists?(id) = chosen == id

      # How wide the columns are until somebody makes one wider: enough for a year of thousands of
      # orders, for September, and for an hour and a name. All four fit in the narrowest window.
      WIDTHS = [140, 160, 130, 200].freeze

      # An item is a path of Dates.
      def browser(_browser, number_of_children_of_item: :none, child: nil, of_item: nil, is_leaf_item: nil, object_value_for_item: nil, should_size_column: nil, for_user_resize: nil, to_width: nil, did_change_last_column: nil, to_column: nil)
        return name_lists if did_change_last_column && to_column
        return for_user_resize ? to_width : WIDTHS.fetch(should_size_column, 170) if should_size_column
        return lines(number_of_children_of_item).size unless number_of_children_of_item == :none
        return [*of_item, lines(of_item).fetch(child).step] if child
        return !line(is_leaf_item.to_a)&.order.nil? if is_leaf_item

        line(object_value_for_item.to_a)&.words
      end

      private

      # What VoiceOver calls the list in each column. AppKit makes one as somebody gets there, with
      # no name.
      LISTS = %w[Years Months Days Orders].freeze
      private_constant :LISTS

      def name_lists = Build.within(columns, Step::NSAccessibilityListRole).zip(LISTS) { |list, name| list.accessibility_label = name if name }

      # The id of the order that somebody got to, or nil.
      def chosen = path_to(columns.selection_index_path)&.then { |path| line(path)&.order }

      # The columns ask for the same lines again and again.
      def lines(path)
        @lines[path.to_a] ||= begin
          @controller.look(path.to_a)
          @shown.lines
        end
      end

      # The one that a path ends with, or nil.
      def line(path)
        *above, step = path
        lines(above).find { |line| line.step == step } if step
      end

      def path_to(places)
        places && Array.new(places.length) { |depth| places.index_at_position(depth) }.reduce([]) { |path, place| [*path, lines(path).fetch(place).step] }
      end

      def say_nothing
        columns.hidden = lines([]).empty?
        @nothing.say(@shown.nothing)
      end

      # Goes back to where somebody was, as far as that is still there.
      def refresh
        path = path_to(columns.selection_index_path).to_a
        @lines = {}
        say_nothing
        columns.load_column_zero
        name_lists
        place = places_of(path)
        columns.selection_index_path = place.drop(1).reduce(Step::NSIndexPath.index_path_with_index(place.first)) { |places, at| places.index_path_by_adding_index(at) } if place.any?
      end

      # Which line of each column a path goes through, until one that is gone.
      def places_of(path)
        path.each_index.map { |depth| lines(path.first(depth)).index { |line| line.step == path[depth] } }.compact
      end
    end
  end
end
