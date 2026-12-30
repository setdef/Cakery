# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "draft_fields"

module Bakery
  module IOS
    # The fields for whoever a cake is for, which an order's sheet and a customer's have.
    module CustomerRows
      private

      def phone = text(Named[:customers, :phone], C::UIKeyboardTypePhonePad, ->(draft) { draft.phone }) { |phone| @controller.phone(phone) }
      def allergies = some(Named[:customers, :allergies], :allergies, Named[:customers, :other]) { Kit.ask_words(@sheet, Named[:customers, :another_allergy], Named[:customers, :such_as_kiwi]) { |text| change { @parts.fetch(:allergies).first.add(text) } } }

      # A field for a name, which nobody's dictionary has to put right.
      def name_field
        C::UITextField.new.tap do |field|
          field.autocapitalization_type = C::UITextAutocapitalizationTypeWords
          field.autocorrection_type = C::UITextAutocorrectionTypeNo
        end
      end
    end

    # What the bakery knows of a customer, to put right on all of their orders.
    class CustomerFields < DraftFields
      include CustomerRows

      private

      def sections = { Named[:customers, :customer] => [name, phone, allergies] }
      def name = text(Named[:customers, :name], C::UIKeyboardTypeDefault, ->(draft) { draft.name }, name_field) { |name| @controller.name(name) }
    end
  end
end
