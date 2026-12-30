# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "screen"
require_relative "field"
require_relative "steppers"

module Bakery
  module IOS
    # A row that only says something.
    class Remark
      attr_reader :cell

      def initialize(title, note = nil)
        content = note ? C::UIListContentConfiguration.value_cell_configuration : C::UIListContentConfiguration.cell_configuration
        content.text = title
        content.secondary_text = note
        content.text_properties.color = C::UIColor.secondary_label_color unless note
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.content_configuration = content
        cell.selection_style = C::UITableViewCellSelectionStyleNone
      end

      def show(_thing, large: false) = nil
      def to_look_at = self
    end

    # A row that leads on, or does something, as somebody taps it. One that `changes` the bakery isn't
    # there for somebody who may only look.
    class Link
      attr_reader :cell

      def initialize(title, note = nil, destructive: false, leads: true, changes: !leads, chosen: false, &act)
        @act = act
        @changes = changes
        content = C::UIListContentConfiguration.value_cell_configuration
        content.text = title
        content.secondary_text = note
        content.text_properties.color = C::UIColor.system_red_color if destructive
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.content_configuration = content
        cell.accessory_type = C::UITableViewCellAccessoryDisclosureIndicator if leads
        cell.accessory_type = C::UITableViewCellAccessoryCheckmark if chosen
      end

      def show(_thing, large: false) = nil
      def to_look_at = (self unless @changes)
      def follow = @act.call(cell)
    end

    # A row that says how the sharing stands. Where there is something to choose, a tap on it
    # leads there.
    class NewsRow < Link
      def initialize(share, &)
        @share = share
        super("", leads: false, changes: false, &)
      end

      def show(_thing, large: false)
        news = Kit.looked(@share).news
        content = C::UIListContentConfiguration.subtitle_cell_configuration
        content.image = Kit.symbol(news.urgent ? "exclamationmark.icloud" : "icloud")
        content.text = news.title
        content.secondary_text = news.text
        cell.content_configuration = content
        cell.accessory_type = news.button ? C::UITableViewCellAccessoryDisclosureIndicator : C::UITableViewCellAccessoryNone
        cell.selection_style = news.button ? C::UITableViewCellSelectionStyleDefault : C::UITableViewCellSelectionStyleNone
        nil
      end
    end

    # A page of the settings: sections of fields and links about one thing. What somebody
    # changes there counts at once, as in the iPhone's Settings.
    class FormScreen < C::UITableViewController
      include Screen

      attr_accessor :sections, :thing, :follows

      # `sections` gives the rows by the title of their section, each time that the page is
      # made anew, and `thing` what they show. The page is also made anew after a change that it
      # `follows`, such as :sharing, or one of several.
      def self.for(counter, title, thing: -> {}, follows: nil, &sections)
        alloc.init_with_style(C::UITableViewStyleInsetGrouped).tap do |screen|
          screen.counter = counter
          screen.title = title
          screen.thing = thing
          screen.sections = sections
          screen.follows = follows
        end
      end

      def view_did_load
        super
        table_view.keyboard_dismiss_mode = C::UIScrollViewKeyboardDismissModeInteractive
        make
        Kit.follow_text_size(self, :show_again)
      end

      # In another size of text, UIKit takes a heading that it has for one section and puts it over
      # another, unless the table asks for all of them again (iOS 27.2.1).
      def show_again
        C.on_main_async do
          refresh
          table_view.reload_data
        end
      end

      # The rows can be others after somebody comes back from one of them.
      def view_will_appear(animated)
        super
        make
      end

      # The rows are made anew for whoever comes back. A page that another one covers isn't told once the
      # sheet goes, so it lets go of them now.
      def view_did_disappear(animated)
        super
        @rows.let_go
      end

      def refresh(what = nil)
        return unless table_view.window || what.nil?
        return make if what && Array(follows).include?(what)

        @rows.show(thing.call, table_view)
        # The rows can have other heights now, such as in another size of text.
        Kit.fit_rows(table_view) if table_view.window
      end

      # Makes the rows anew, as there can be others now.
      def make
        @rows&.let_go
        @rows = FormRows.new(sections.call)
        table_view.data_source = @rows
        table_view.delegate = @rows
        table_view.reload_data
        refresh
      end
    end

    # The rows of a page.
    class FormRows < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      def initialize(sections)
        super()
        @sections = sections
      end

      def show(thing, table) = @sections.each_value { |rows| rows.each { |row| row.show(thing, large: Kit.large_text?(table)) } }

      def let_go
        Steppers.give_back(@sections.values.flatten)
        @sections = {}
      end

      def number_of_sections_in_table_view(_table) = @sections.size

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil, did_select_row_at_index_path: nil)
        return @sections.values[number_of_rows_in_section].size if number_of_rows_in_section
        return row(cell_for_row_at_index_path).cell if cell_for_row_at_index_path
        return @sections.keys[title_for_header_in_section] if title_for_header_in_section

        table.deselect_row_at_index_path(did_select_row_at_index_path, animated: true)
        row(did_select_row_at_index_path).then { |chosen| chosen.follow if chosen.is_a?(Link) }
      end

      private

      def row(path) = @sections.values[path.section][path.row]
    end
  end
end
