# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The shelves: what is on each, what the orders leave of it, and how full it is.
    class PantryRoom < Step::NSViewController
      adopt :NSUserInterfaceValidations

      attr_reader :table, :sheet, :card

      def initialize(desk, office)
        @desk = desk
        @office = office
        @controller, @shown = desk.house.pantry #: [Controllers::Pantry, ViewModels::PantryRoom]
        @card = Card.saying(@shown.nothing_selected, self, @shown.card_buttons.to_h { |command| [command.title, command.act] })
        super()
      end

      def load_view
        @table = ThingTable.showing(columns, opens: "putAwayDelivery:", menu: Menus.context(Menus.presenter.shelf)) { look.shelves }
        table.row_height = 28
        table.accessibility_label = @shown.table
        @desk.memory.table(table, "pantry")
        table.when_empty { @shown.nothing }
        @acts = @shown.buttons.map { |command| Build.button(command.title, self, command.act) }
        table.when_chosen do
          look
          @acts.each { |button| button.enabled = validate_user_interface_item(button) }
          card.show(@shown.card)
        end
        head = Build.row(Build.title(@shown.title), Build.space, *@acts)
        self.view = Build.fill(Step::NSView.new, Build.column(head, table.surface, spacing: 14), margin: 16)
        @desk.watch_from(self) { |what| table.refresh if %i[orders pantry].include?(what) }
        table.refresh
      end

      def put_away_delivery(_sender) = fill_in(:came_in)
      def count_shelf(_sender) = fill_in(:counted)
      def take_off_lost(_sender) = fill_in(:lost)
      def new_ingredient(_sender) = open_sheet(IngredientSheet.new(@desk.house.ingredient))
      def edit_ingredient(_sender) = table.chosen&.then { |shelf| open_sheet(IngredientSheet.new(@desk.house.ingredient(shelf.id))) }
      # Nobody asks whether to, since Undo takes it back.
      def drop_ingredient(_sender) = table.chosen&.then { |shelf| @desk.house.ingredient(shelf.id).first.drop }

      # Which cakes take it, beside its shelf, or in a window that stays.
      def show_takers(_sender) = table.chosen&.then { |shelf| @office.takers_of(shelf.id).show_beside(table.rect_of_row(table.selected_row), table) }
      def keep_takers(_sender) = table.chosen&.then { |shelf| @office.takers_of(shelf.id).keep }

      def validate_user_interface_item(item) = @shown.on.include?(item.action)

      private

      # What there is now, with the selected shelf.
      def look
        @controller.look(table.chosen&.id)
        @shown
      end

      def fill_in(way)
        shelf = table.chosen or return
        controller, form = @desk.house.shelf_entry(shelf.id, way)
        open_sheet(ShelfSheet.new(controller, form))
      end

      def open_sheet(sheet)
        @sheet = sheet
        sheet.open_on(view.window) if view.window
      end

      def columns
        titles = @shown.columns
        [Column.new("ingredient", titles.fetch("ingredient"), 130, ->(shelf) { shelf.name }), Column.new("place", titles.fetch("place"), 160, ->(shelf) { shelf.place }),
         Column.new("shelf", titles.fetch("shelf"), 90, ->(shelf) { shelf.on_shelf }), Column.new("left", titles.fetch("left"), 130, ->(shelf) { left(shelf) }),
         Column.new("level", titles.fetch("level"), 120, ->(shelf) { level(shelf) })]
      end

      def level(shelf) = Drawn.new([shelf.level, shelf.fullness], -> { meter(shelf) })

      def meter(shelf)
        Meter.new.tap do |level|
          level.level_indicator_style = Step::NSLevelIndicatorStyleContinuousCapacity
          level.max_value = 1
          level.double_value = shelf.level
          # Below these, the level turns yellow and then red.
          level.warning_value = shelf.low_at
          level.critical_value = shelf.nothing_at
          level.accessibility_label = shelf.fullness
        end
      end

      # What runs low has a sign as well as a color, since not everybody can tell colors apart.
      def left(shelf) = shelf.low ? Drawn.new(shelf.left, -> { Build.row(Build.label(shelf.left), Build.warning_sign(@shown.runs_low), spacing: 6) }) : shelf.left
    end
  end
end
