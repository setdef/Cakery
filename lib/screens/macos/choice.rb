# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A field that completes what somebody types from a list, and takes what isn't on it. The
    # block hears of each key, and of a choice from the list.
    class Choice < Step::NSComboBox
      def self.of(names, value = "", width: 180, example: "", says: nil, &heard)
        new.tap do |choice|
          choice.add_items_with_object_values(names)
          choice.completes = true
          choice.number_of_visible_items = 12
          choice.string_value = value
          choice.placeholder_string = example
          choice.accessibility_label = says if says
          choice.target = choice
          choice.action = :chosen
          choice.heard = heard
          Build.width(choice, width)
        end
      end

      attr_writer :heard

      # Offers other names.
      def list(names)
        return if names == object_values.to_a

        remove_all_items
        add_items_with_object_values(names)
      end

      def text = (current_editor&.string || string_value).strip

      def text_did_change(notification)
        super
        @heard&.call
      end

      def chosen(_sender) = @heard&.call
    end
  end
end
