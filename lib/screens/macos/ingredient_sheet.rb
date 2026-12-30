# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # An ingredient, to change or to add: its name, its unit, its shelf, and what it comes in.
    class IngredientSheet
      # The rows for what it comes in, one more than it has, and at least so many.
      PACKAGES = 2

      attr_reader :sheet, :name, :unit, :place, :room, :packages, :contains, :harmless

      # `filling` is what House#ingredient gives.
      def initialize(filling)
        @controller, @ingredient, parts = filling
        @names = parts.fetch(:contains)
        @controller.look
        ingredient = @ingredient
        @name = text(ingredient.name, Named[:pantry, :flour]) { show }
        @unit = text(ingredient.unit, "lb", 60) { show }
        @place = text(ingredient.place, Named[:pantry, :storeroom_bins])
        @room = NumberField.typed(ingredient.room) { show }
        @contains = Picks.new(Named[:pantry, :contains], -> { @names }, width: 220, example: Named[:pantry, :such_as_milk]) { show }.tap(&:show)
        @harmless = Step::NSButton.checkbox_with_title(Named[:pantry, :nothing_that_people_are_allergic_to], target: nil, action: nil)
        @harmless.state = ingredient.harmless ? Step::NSControlStateValueOn : Step::NSControlStateValueOff
        lines = ingredient.packages
        @packages = Array.new([lines.size + 1, PACKAGES].max) { |index| PackageRow.new(lines[index]) { show } }
        @sheet = Sheet.new(ingredient.title, form, done: ingredient.done) { write_down }
        show
      end

      def open_on(window) = sheet.open_on(window, name)

      private

      def text(value, example, width = 220, &) = TextField.with(value, example:, width:, &)

      def form
        rows = Build.form({ Named[:pantry, :name] => name, Named[:pantry, :unit] => Build.row(unit, Build.note(Named[:pantry, :leave_it_empty_for_what_you])), Named[:pantry, :contains] => Build.column(contains.view, harmless, spacing: 6), Named[:pantry, :where_it_is] => place, Named[:pantry, :room_for] => room }
          .merge(packages.each_with_index.to_h { |row, index| [index.zero? ? Named[:pantry, :comes_in] : Named[:pantry, :or_in, " " * (index - 1)], row.view] }), tops: { Named[:pantry, :contains] => 3 })
        Build.width(rows, 460)
      end

      # Says why it isn't done yet.
      def show
        read
        @controller.look
        [room, *packages.map(&:holds)].each { |field| field.unit = @ingredient.unit }
        sheet&.ready(@ingredient.trouble.nil?, why: @ingredient.trouble)
      end

      def read
        @controller.name(name.text)
        @controller.unit(unit.text)
        @controller.place(place.text)
        @controller.room(room.text)
        @controller.packages(packages.map(&:read))
      end

      def write_down
        read
        @names.first.choose(contains.chosen)
        @controller.harmless(harmless.state == Step::NSControlStateValueOn) if contains.chosen.empty?
        @controller.write_down
      end
    end

    # What an ingredient comes in: a word for one, a word for several, and how much it holds.
    class PackageRow
      attr_reader :view, :one, :several, :holds

      # `line` is a PackageLine, or nil for a row to add another by.
      def initialize(line, &)
        @one = TextField.with(line&.one.to_s, example: Named[:pantry, :bag], width: 80, says: Named[:pantry, :one_of_them], &)
        @several = TextField.with(line&.several.to_s, example: Named[:pantry, :bags], width: 80, says: Named[:pantry, :several_of_them], &)
        @holds = NumberField.typed(line&.holds.to_s, width: 60, says: Named[:pantry, :how_much_one_holds], &)
        @view = Build.row(one, Build.label("or"), several, Build.label("of"), holds)
      end

      def read = { one: one.text, several: several.text, holds: holds.text }
    end
  end
end
