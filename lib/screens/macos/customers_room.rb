# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Who has ordered here, and what the bakery knows of them.
    class CustomersRoom < Step::NSViewController
      adopt :NSUserInterfaceValidations

      COLUMNS = [
        Column.new("name", Named[:customers, :name], 160, ->(line) { line.name }), Column.new("phone", Named[:customers, :phone], 120, ->(line) { line.phone }),
        Column.new("allergies", Named[:customers, :allergies], 130, ->(line) { line.allergies }), Column.new("orders", Named[:customers, :orders], 60, ->(line) { line.orders }),
        Column.new("latest", Named[:customers, :latest_pickup], 130, ->(line) { line.latest })
      ].freeze

      attr_reader :table, :sheet, :card

      def initialize(desk, office)
        @desk = desk
        @office = office
        @controller, @shown = desk.house.customers
        @card = Card.saying(Named[:customers, :no_customer_selected], self, { Named[:customers, :edit] => "editCustomer:" })
        super()
      end

      def load_view
        @table = ThingTable.showing(COLUMNS, opens: "editCustomer:", menu: Menus.context(Menus.presenter.customer)) { look.rows }
        table.accessibility_label = Named[:customers, :customers]
        @desk.memory.table(table, "customers")
        table.when_empty { @shown.nothing }
        @acts = [Build.button(Named[:customers, :show_orders], self, "showCustomerOrders:"), Build.button(Named[:customers, :new_order], self, "newOrderForCustomer:")]
        table.when_chosen do
          @acts.each { |button| button.enabled = validate_user_interface_item(button) }
          card.show(look.card)
        end
        self.view = Build.fill(Step::NSView.new, Build.column(Build.row(Build.title(Named[:customers, :customers]), Build.space, *@acts), table.surface, spacing: 14), margin: 16)
        @desk.watch_from(self) { |what| table.refresh if what == :orders }
        table.refresh
      end

      def edit_customer(_sender)
        form = table.chosen&.then { |line| @desk.house.customer_form(line.id) } or return
        @sheet = CustomerSheet.new(form)
        sheet.open_on(view.window) if view.window
      end

      def show_customer_orders(_sender) = chosen&.then { |line| @office.main_window.look_for(line.name) }
      def new_order_for_customer(_sender) = chosen&.then { |line| @office.fill_in(customer: line.id) }
      def forget_customer(_sender) = chosen&.then { |line| @office.forget(line.id) }
      def validate_user_interface_item(item) = !chosen.nil? && @desk.allows?(item.action)

      private

      def chosen = table.chosen

      # Who there is now, with the selected customer.
      def look
        @controller.look("", chosen&.id)
        @shown
      end
    end
  end
end
