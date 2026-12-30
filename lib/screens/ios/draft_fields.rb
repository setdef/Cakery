# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "field"
require_relative "line_above_keys"
require_relative "steppers"

module Bakery
  module IOS
    # The fields of a sheet, in sections, and what each changes in the draft that somebody fills
    # in there.
    class DraftFields < C::NSObject
      adopt :UITableViewDataSource, :UITableViewDelegate

      # `filling` is a form from the `house`, with its controller and its parts, and `sheet` the DraftSheet.
      def initialize(house, filling, sheet)
        super()
        @house = house
        @controller, @draft, @parts = filling
        @controller.look
        @sheet = sheet
        @sections = sections
        @seen = []
      end

      def show(table)
        @controller.look
        @sections.each_value { |fields| fields.each { |field| field.show(@draft, large: Kit.large_text?(table)) } }
        said = @said
        @said = warnings
        @waits = nil
        @said.each_key { |title| table.footer_view_for_section(place(title))&.then { |footer| warn_in(footer, title) } }
        # The rows can have other heights now.
        Kit.fit_rows(table, tell_more(table, said))
      end

      # Whether there is a warning that somebody had no chance to see. It is brought before them then, and
      # whoever is done can wait once.
      def warn_first?(table)
        see(table)
        title, words = @said.find { |_, some| (some - @seen).any? }
        return false unless title

        @seen |= words
        # What is Done to VoiceOver shows as a check mark.
        @waits = [title, format(@draft.waits, Named[:orders, :the_check_mark])]
        table.footer_view_for_section(place(title))&.then { |footer| warn_in(footer, title) }
        Kit.fit_rows(table, ->(_finished) { @sheet && seek(table, title) })
        announce(title, [*words, format(@draft.waits, Named[:orders, :done])])
        true
      end

      def scroll_view_did_scroll(table) = (see(table) if (@said.to_h.values.flatten - @seen).any?)

      # Forgets the sheet and its controls once somebody closed it. Each control has a
      # block that has this, so none of them would ever go otherwise.
      def let_go
        Steppers.give_back(@sections.values.flatten)
        @sections = @said = {}
        @sheet = @line = @line_over = nil
      end

      def number_of_sections_in_table_view(_table) = @sections.size

      # The other methods of both protocols start with tableView:, so in Ruby they are one.
      def table_view(_table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil, view_for_footer_in_section: nil)
        return @sections.values[number_of_rows_in_section].size if number_of_rows_in_section
        return @sections.values[cell_for_row_at_index_path.section][cell_for_row_at_index_path.row].cell if cell_for_row_at_index_path
        return @sections.keys[title_for_header_in_section] if title_for_header_in_section

        title = @sections.keys[view_for_footer_in_section]
        warn_in(C::UITableViewHeaderFooterView.alloc.init_with_reuse_identifier(nil), title) if warnings.key?(title)
      end

      # What stands above the fields, or nil.
      def picture = nil

      private

      # What somebody should know before they are done, by the title of the section that it stands under.
      def warnings = {}
      def place(title) = @sections.keys.index(title)

      # Has VoiceOver say each warning that somebody's change brought. Gives what goes to one that is worth
      # that, once the rows have their heights.
      def tell_more(table, said)
        brought = said ? @said.to_h { |title, words| [title, words - said.fetch(title)] }.reject { |_, words| words.empty? } : {}
        brought.each { |title, words| announce(title, words) }
        sought = brought.keys.find { |title| seeks?(title) }
        ->(_finished) { @sheet && show_warning(table, sought) }
      end

      # Goes to a warning that is worth it, unless somebody types under its section. A scroll would then
      # take the field from them, so the warning comes above the keys.
      def show_warning(table, sought)
        return see(table) if say_above_keys(table) || !sought

        seek(table, sought)
      end

      # Puts the warnings of the section where somebody types above the keys, once the keys cover them
      # where they stand. They stay until that field gives up the keys, or they are gone.
      def say_above_keys(table)
        title, field = typing_in
        words = title && @said[title]
        unless words && (@line&.under?(field) || !in_sight?(table, title))
          @line_over&.then { |over| @line.leave(over) }
          return @line_over = nil
        end

        warn_above_keys(table, field, words)
        @seen |= words
      end

      def warn_above_keys(table, field, words)
        @line ||= LineAboveKeys.new(table, C::UIFontTextStyleFootnote, color: C::UIColor.system_red_color,
                                    largest: C::UIContentSizeCategoryExtraExtraExtraLarge, sideways: C::UIContentSizeCategoryExtraLarge)
        @line.say(words.join("\n"))
        @line_over&.then { |over| @line.leave(over) unless over == field }
        @line.under(@line_over = field)
      end

      # The title of the section whose field has the keys, and that field, or nil.
      def typing_in
        @sections.each do |title, rows|
          field = rows.filter_map { |row| row.typing if row.is_a?(Field) }.first
          return [title, field] if field
        end
        nil
      end

      def announce(title, words) = C.ui_accessibility_post_notification(C::UIAccessibilityAnnouncementNotification, Named[:orders, :under, title, words.join("\n")])

      # The table only guesses how high the rows are that nobody has seen, so the first try can miss.
      def seek(table, title)
        4.times do
          break if in_sight?(table, title)

          table.scroll_rect_to_visible(table.rect_for_footer_in_section(place(title)), animated: false)
          table.layout_if_needed
        end
      end

      # Notes the warnings that nothing covers now.
      def see(table) = @said.each { |title, words| @seen |= words if in_sight?(table, title) }

      def in_sight?(table, title)
        return false unless table.window

        covered = table.adjusted_content_inset
        footer = table.rect_for_footer_in_section(place(title))
        footer.origin.y >= table.bounds.origin.y + covered.top - 1 && footer.origin.y + footer.size.height <= table.bounds.origin.y + table.bounds.size.height - covered.bottom + 1
      end

      # Whether the sheet goes to a warning under a section, which moves what somebody has under their finger.
      def seeks?(_title) = false

      def warn_in(footer, title)
        content = C::UIListContentConfiguration.grouped_footer_configuration
        content.text = [*warnings.fetch(title), *(@waits.last if @waits&.first == title)].join("\n")
        content.text_properties.color = C::UIColor.system_red_color
        footer.content_configuration = content
        footer
      end

      def field(title, control, show, **, &)
        Field.new(title, control, show:, **) { |changed| change { yield changed } }
      end

      # The sheet shows what a change makes of the draft.
      def change
        yield
        @sheet.show
      end

      def text(title, keyboard, read, field = C::UITextField.new, &change)
        Kit.text_field(title, keyboard, field)
        field(title, field, ->(draft, control) { control.text = read.call(draft) unless control.editing? }, event: C::UIControlEventEditingChanged, wide: true) { |control| change.call(control.text) }
      end

      # A button whose menu has a check mark at each of the names that somebody chose, by the name of that part, and `more`
      # at its end for one that isn't there, which the block asks for.
      def some(title, part, more, &ask)
        show = lambda do |_draft, control|
          names = Kit.looked(@parts.fetch(part))
          control.set_title(names.chosen.empty? ? Named[:orders, :none] : names.chosen.join(", "), for_state: C::UIControlStateNormal)
          control.menu = to_choose(@parts.fetch(part).first, names, more, ask)
          nil
        end
        Field.new(title, Kit.choosing, show:)
      end

      # Made here, where the button isn't, since UIKit has the blocks of its menu.
      def to_choose(controller, names, more, ask)
        chosen = names.chosen
        Kit.menu("", names.all.map { |one| Kit.action(one, chosen: chosen.include?(one)) { change { controller.toggle(one) } } } + [Kit.action(more) { ask.call }])
      end
    end
  end
end
