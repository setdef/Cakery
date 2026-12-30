# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the bakery knows of a customer, to put right on all of their orders.
    class CustomerSheet
      attr_reader :sheet, :name, :phone, :allergies

      # `filling` is what House#customer_form gives.
      def initialize(filling)
        @controller, @form, parts = filling
        @controller.look
        form = @form
        @name = TextField.with(form.name, width: 220) { show }
        @phone = TextField.with(form.phone, width: 140) { show }
        @allergies = Picks.new(Named[:customers, :allergies], -> { parts.fetch(:allergies) }, example: Named[:customers, :such_as_milk]).tap(&:show)
        @sheet = Sheet.new(form.title, Build.form({ Named[:customers, :name] => name, Named[:customers, :phone] => phone, Named[:customers, :allergies] => allergies.view }, tops: { Named[:customers, :allergies] => 3 }), done: Named[:customers, :save]) { write_down(parts.fetch(:allergies).first) }
      end

      def open_on(window) = sheet.open_on(window, name)

      private

      def show
        @controller.name(name.text)
        @controller.phone(phone.text)
        @controller.look
        sheet.ready(@form.complete)
      end

      # What somebody still types counts.
      def write_down(names)
        show
        names.choose(allergies.chosen)
        @controller.write_down
      end
    end
  end
end
