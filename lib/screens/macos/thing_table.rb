# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What a cell shows that is no text: what that is `of`, by which a table tells whether it has
    # changed, and what makes the view of it.
    Drawn = Data.define(:of, :make)

    # A column of a table: its name, its title, its width, what it shows of a thing, which is a
    # text or a Drawn, and the least width that it is of use with.
    Column = Data.define(:name, :title, :width, :shows, :least)

    class Column
      def initialize(name:, title:, width:, shows:, least: [width * 0.6, 40].max) = super
    end

    # A table of things of one kind, a row for each. One can be selected, opened by Return or
    # a double click, and asked for its menu, whatever the things are.
    class ThingTable < Step::NSTableView
      adopt :NSTableViewDataSource, :NSTableViewDelegate

      # `opens` is the action that opens the selected thing, and `menu` what a thing can be
      # asked to do. The block gives the things to show, each with an `id`.
      def self.showing(columns, opens:, menu:, &things) = new.tap { |table| table.set_up(columns, opens:, menu:, &things) }

      def set_up(columns, opens:, menu:, &things)
        @columns = columns.to_h { |column| [column.name, column] }
        @things = things
        @shown = []
        @rows = []
        @written = {}
        columns.each { |column| add_table_column(table_column(column)) }
        self.style = Step::NSTableViewStyleInset
        self.uses_alternating_row_background_colors = true
        self.column_autoresizing_style = Step::NSTableViewUniformColumnAutoresizingStyle
        self.menu = menu
        self.data_source = self
        self.delegate = self
        @opens = opens
        self.target = self
        self.double_action = :open_chosen
      end

      # Opens the selected thing, for somebody who may, as the menu bar would.
      def open_chosen(_sender)
        Step::NSApplication.shared_application.send_action(@opens, to: nil, from: self) if Menus.applies?(Menus.plain("", @opens))
      end

      # The block hears of another selected thing, and of each refresh.
      def when_chosen(&block) = tap { @when_chosen = block }

      # The block gives what to say in the place of the things while there are none, a Nothing of
      # the view models.
      def when_empty(&says) = tap { @when_empty = says }

      # The table in what scrolls it, with room for what `when_empty` says.
      def surface
        scroll = Build.scroll(self)
        return scroll unless @when_empty

        nothing = @nothing = Nothing.new
        scroll.background_color = background_color
        Build.center(Build.fill(Step::NSView.new, scroll), nothing.view)
      end

      # The selected thing, or nil.
      def chosen = selected_row.negative? ? nil : @shown[selected_row]

      # Shows the things as they stand, and keeps the selected one selected.
      def refresh
        id = chosen_id
        @refreshing = true
        @shown = @things.call
        say_nothing
        show_rows unless hidden?
        mark(id)
        @when_chosen&.call
      ensure
        @refreshing = false
      end

      # Selects the thing that is selected elsewhere, among the same things.
      def choose_again
        @refreshing = true
        mark(chosen_id)
        @when_chosen&.call
      ensure
        @refreshing = false
      end

      def choose(id) = place_of(id)&.then { |row| choose_row(row) && scroll_row_to_visible(row) }

      # A click for the menu selects the thing that the menu is for. AppKit gives what somebody chooses
      # there to the window with the keyboard, which can be another one until then.
      def menu_for_event(event)
        window&.then { |window| window.make_key_window unless window.key_window? }
        row = row_at_point(convert_point(event.location_in_window, from_view: nil))
        choose_row(row) unless row.negative?
        row.negative? ? nil : super
      end

      def key_down(event) = event.characters == "\r" ? open_chosen(self) : super

      # Columns that are wider together than the table has room for, as on a small screen, share
      # what there is.
      def view_did_move_to_window
        super
        Step.on_main_async { superview&.then { |room| size_to_fit if frame.size.width > room.frame.size.width } }
      end

      def number_of_rows_in_table_view(_table) = @rows.size

      # AppKit lists the rows of a hidden table too, and VoiceOver would find them there.
      def accessibility_rows = hidden? ? [] : super
      def accessibility_children = hidden? ? [*table_columns.to_a, *header_view] : super

      def table_view(table, view_for_table_column: nil, row: nil, pasteboard_writer_for_row: nil, sort_descriptors_did_change: :none)
        return pick_up(@shown.fetch(pasteboard_writer_for_row)) if pasteboard_writer_for_row
        # What it was sorted by before is nil the first time.
        return sort unless sort_descriptors_did_change == :none

        name = view_for_table_column.identifier
        shown = @columns.fetch(name).shows.call(@rows.fetch(row))
        (@written[row] ||= {})[name] = shown
        shown.is_a?(Drawn) ? shown.make.call : Build.cell(table, name, shown)
      end

      def table_view_selection_did_change(_notification) = @refreshing || @when_chosen&.call

      private

      # Says why there is nothing, in the place of the rows, or shows these again. The table keeps the
      # rows that it had, hidden behind the words. AppKit otherwise makes each view in them anew once
      # there is something again, as at the end of a search, which takes longer than an act may.
      def say_nothing
        nothing = @nothing or return
        empty = @shown.empty?
        nothing.say((@when_empty.call if empty))
        return self.uses_alternating_row_background_colors = !empty if takes_drops?

        hide(empty) unless empty == hidden?
      end

      # Whether somebody can drop something on the list, also while it is empty. Nothing can be dropped
      # on a hidden view.
      def takes_drops? = false

      # Whoever has the keyboard here has it again afterward. AppKit would hand it on to the next field.
      def hide(empty)
        @had_keyboard = window&.first_responder == self if empty
        window&.make_first_responder(nil) if empty && @had_keyboard
        self.hidden = empty
        enclosing_scroll_view&.draws_background = empty
        window&.make_first_responder(self) if !empty && @had_keyboard && window&.first_responder == window
      end

      def chosen_id = chosen&.id
      def mark(id) = row_of(id).then { |row| row ? choose_row(row) : deselect_all(nil) }

      # Most often the one that is selected is still in its place among years of others.
      def row_of(id)
        return unless id

        here = selected_row
        return here if here >= 0 && @shown[here]&.id == id

        place_of(id)
      end

      # A list of the orders of years tells the place of one without making its rows.
      def place_of(id) = @shown.is_a?(Array) ? @shown.index { |thing| thing.id == id } : @shown.place_of(id)

      # Puts what has changed into the rows that are there. When a table is read anew, AppKit
      # makes each of its cells again, which takes longer than an act may.
      def show_rows
        before = @rows.size
        @rows = @shown
        rows = [] #: Array[Integer]
        enumerate_available_row_views_using_block { |_view, row| rows << row }
        return reload_data if rows.empty?

        note_number_of_rows_changed unless before == @shown.size
        others = rows.select { |row| row < @shown.size }.flat_map { |row| write_in(row) }
        return if others.empty?

        reload_data_for_row_indexes(places(others.map(&:first)), column_indexes: places(others.map(&:last)))
      end

      # Writes the texts of a row that changed. Returns the places of its other cells that changed,
      # each by its row and its column, to make anew.
      def write_in(row)
        thing = @shown.fetch(row)
        written = @written[row] || {}
        written.keys.filter_map do |name|
          before = written.fetch(name)
          now = @columns.fetch(name).shows.call(thing)
          next if now == before || (before.is_a?(Drawn) && now.is_a?(Drawn) && now.of == before.of)

          column = column_with_identifier(name)
          next [row, column] if [before, now].any?(Drawn)

          view_at_column(column, row:, make_if_necessary: false)&.text_field&.string_value = now
          written[name] = now
          nil
        end
      end

      def places(numbers) = Step::NSMutableIndexSet.new.tap { |set| numbers.uniq.each { |number| set.add_index(number) } }
      def choose_row(row) = select_row_indexes(Step::NSIndexSet.index_set_with_index(row), by_extending_selection: false) || true
      # Nobody drags or sorts these things, unless a table says how.
      def pick_up(_thing) = nil
      def sort = nil

      def table_column(column)
        Step::NSTableColumn.alloc.init_with_identifier(column.name).tap do |made|
          made.title = column.title
          made.width = column.width
          made.min_width = column.least
        end
      end
    end

    # What is in the place of a list with nothing in it: why, and what to do first.
    class Nothing
      # What the button for each act sends.
      ACTIONS = {
        new_order: "newOrder:", new_order_on_day: "newOrderOnDay:", set_up: "showSettings:", end_search: "endSearch:", new_ingredient: "newIngredient:", new_flavor: "newFlavor:", new_showpiece: "newShowpiece:",
        put_back: "putBackBeginnings:"
      }.freeze
      # The acts that ask for more in a sheet, whose buttons have an ellipsis.
      ASK = %i[new_ingredient new_flavor new_showpiece].freeze

      # What stands on the button for an act.
      def self.button(nothing, act) = "#{nothing.name(act)}#{'…' if ASK.include?(act)}"

      attr_reader :view

      def initialize
        @title = Build.title("")
        @title.set_content_compression_resistance_priority(1000.0, for_orientation: Step::NSLayoutConstraintOrientationHorizontal)
        @text = Build.explanation("", 320)
        @text.alignment = Step::NSTextAlignmentCenter
        @buttons = Build.row
        @view = Build.column(@title, @text, @buttons, spacing: 10)
        view.alignment = Step::NSLayoutAttributeCenterX
      end

      # Shows a Nothing of the view models, or hides with nil, as there is something in the list.
      def say(nothing)
        view.hidden = nothing.nil?
        return unless nothing

        @title.string_value = nothing.title
        @text.string_value = nothing.text
        @text.hidden = nothing.text.empty?
        @buttons.arranged_subviews.to_a.each(&:remove_from_superview)
        nothing.acts.each { |act| @buttons.add_arranged_subview(Build.button(Nothing.button(nothing, act), nil, ACTIONS.fetch(act))) }
      end
    end
  end
end
