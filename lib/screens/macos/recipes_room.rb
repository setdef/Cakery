# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The flavors that the bakery bakes.
    class RecipesRoom < Step::NSViewController
      adopt :NSUserInterfaceValidations

      attr_reader :table, :card, :sheet

      def initialize(desk)
        @desk = desk
        @controller, @shown = desk.house.recipes
        @card = Card.saying(Named[:recipes, :no_flavor_selected], self, {})
        super()
      end

      def load_view
        @table = ThingTable.showing(columns, opens: "editFlavor:", menu: Menus.context(Menus.presenter.flavor)) { look.flavors }
        table.accessibility_label = Named[:recipes, :flavors]
        @desk.memory.table(table, "recipes")
        table.when_empty { @shown.nothing }
        @acts = [Build.button(Named[:recipes, :new_flavor], self, "newFlavor:"), Build.button(Named[:recipes, :edit], self, "editFlavor:")]
        table.when_chosen do
          look
          @acts.each { |button| button.enabled = validate_user_interface_item(button) }
          card.show(@shown.card)
        end
        head = Build.row(Build.title(Named[:recipes, :recipes]), Build.space, *@acts)
        self.view = Build.fill(Step::NSView.new, Build.column(head, table.surface, spacing: 14), margin: 16)
        @desk.watch_from(self) { |what| table.refresh if %i[orders pantry].include?(what) }
        table.refresh
      end

      def new_flavor(_sender) = open_sheet(nil)
      def edit_flavor(_sender) = table.chosen&.then { |flavor| open_sheet(flavor) }
      # Nobody asks whether to, since Undo takes it back. The orders for it stay.
      def drop_flavor(_sender) = table.chosen&.then { |flavor| @controller.drop(flavor.id) }

      def validate_user_interface_item(item)
        case item.action
        when "newFlavor:" then @shown.addable
        when "dropFlavor:" then @shown.droppable
        else @shown.changeable
        end
      end

      private

      # What there is now, with the selected flavor.
      def look
        @controller.look(table.chosen&.id)
        @shown
      end

      def open_sheet(flavor)
        @sheet = FlavorSheet.new(@desk.house.recipe(flavor&.id))
        sheet.open_on(view.window) if view.window
      end

      def columns
        [Column.new("flavor", Named[:recipes, :flavor], 130, ->(flavor) { flavor.name }), Column.new("contains", Named[:recipes, :contains], 150, ->(flavor) { flavor.contains }),
         Column.new("takes", Named[:recipes, :a_tier_takes], 330, ->(flavor) { flavor.takes })]
      end
    end
  end
end
