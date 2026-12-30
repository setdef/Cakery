# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What an order or a cake is on the pasteboard, so that somebody can drag it to where
    # it belongs in the office, or an order as a text into another app.
    module Carrying
      ORDER = "com.setdef.step.example.bakery.order"
      # One of the showpieces, by its id.
      CAKE = "com.setdef.step.example.bakery.cake"

      # `line` is an OrderRow.
      def self.pick_up(line)
        Step::NSPasteboardItem.new.tap do |item|
          item.set_string(line.id, for_type: ORDER)
          item.set_string(line.as_text, for_type: Step::NSPasteboardTypeString)
        end
      end

      def self.pick_up_cake(id) = Step::NSPasteboardItem.new.tap { |item| item.set_string(id, for_type: CAKE) }

      # The id of the order that somebody drags, or nil.
      def self.order(dragging) = dragging.dragging_pasteboard.string_for_type(ORDER)
      # The id of the showpiece that somebody drags, or nil.
      def self.cake(dragging) = dragging.dragging_pasteboard.string_for_type(CAKE)
    end
  end
end
