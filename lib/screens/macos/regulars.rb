# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # The menu of those who ordered before, in the field for a customer's name. AppKit asks for each
    # as it shows it. A menu that has them all takes long to fill with the customers of years, and
    # every form of an order has one.
    class Regulars < Step::NSObject
      adopt :NSComboBoxDataSource, :NSComboBoxDelegate

      # The block gives the names, in their order.
      def initialize(&names)
        super()
        @names = names
      end

      # Offers them in a box, which is then complete once somebody has typed enough.
      def offer_in(box)
        box.uses_data_source = true
        box.data_source = self
        box.delegate = self
        box.completes = true
      end

      # Somebody can have ordered for the first time since.
      def combo_box_will_pop_up(notification) = notification.object.reload_data

      def number_of_items_in_combo_box(_box) = names.size

      def combo_box(_box, object_value_for_item_at_index: nil, completed_string: nil, index_of_item_with_string_value: nil)
        return names[object_value_for_item_at_index] if object_value_for_item_at_index
        return completed(completed_string) if completed_string

        names.index(index_of_item_with_string_value) || Step::NSNotFound
      end

      private

      def names = @names.call

      # What somebody typed, with the rest of the first name that begins so, whatever its case.
      def completed(typed)
        name = names.find { |one| one[0, typed.size].to_s.casecmp?(typed) }
        name && "#{typed}#{name[typed.size..]}"
      end
    end
  end
end
