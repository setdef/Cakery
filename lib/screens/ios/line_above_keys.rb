# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # A line right above the keys, for what somebody checks what they type by. Under the fields, the
    # keyboard covers it in large text, and on an iPhone held sideways in any. It grows with the size
    # of text up to a largest, as the bars do, since more would leave no room for the field.
    class LineAboveKeys
      # `table` has the fields. `largest` is the size of text that the line grows to, and `sideways` that
      # on an iPhone held so, where there is less room between the title and the keys.
      def initialize(table, style, largest:, sideways:, color: C::UIColor.label_color)
        @table = C::WeakRef.new(table)
        @largest = largest
        @sideways = sideways
        @fields = []
        @label = Kit.label("", style, color:)
        @view = C::UIInputView.alloc.init_with_frame(C::CGRect[0, 0, 0, 0], input_view_style: C::UIInputViewStyleKeyboard)
        @view.allows_self_sizing = true
        @view.translates_autoresizing_mask_into_constraints = false
        # The keyboard has no background there, and the rows would show between the letters.
        @view.background_color = C::UIColor.system_background_color
        Kit.fill(@view, @label, @view.safe_area_layout_guide, margin: 2.0)
      end

      def say(words)
        compact = @table.trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact
        @label.maximum_content_size_category = compact ? @sideways : @largest
        @label.text = words
      end

      # Stands above the keys whenever this field has them.
      def under(field)
        return if under?(field)

        @fields << field
        field.input_accessory_view = @view
        field.reload_input_views if field.editing?
      end

      def leave(field)
        return unless @fields.delete(field)

        field.input_accessory_view = nil
        field.reload_input_views if field.editing?
      end

      def under?(field) = @fields.include?(field)
    end
  end
end
