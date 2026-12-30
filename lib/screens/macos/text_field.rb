# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A field that somebody types into, whose block hears of each key.
    class TextField < Step::NSTextField
      # `example` shows while it is empty, and `says` is what VoiceOver calls it where it has
      # no caption.
      def self.with(value = "", width: 180, example: "", says: nil, &heard)
        new.tap do |field|
          field.text = value
          field.placeholder_string = example
          field.accessibility_label = says if says
          field.heard = heard
          Build.width(field, width)
        end
      end

      attr_writer :heard

      def text = (current_editor&.string || string_value).strip
      def text=(text)
        self.string_value = text.to_s
      end

      # Whether what somebody typed says nothing here. It is red then.
      def wrong? = false

      def text_did_change(notification)
        super
        show_whether_wrong
        @heard&.call
      end

      def show_whether_wrong
        self.text_color = wrong? ? Step::NSColor.system_red_color : Step::NSColor.control_text_color
      end
    end

    # A field for the sizes of a cake's tiers, from the top: 6, 9 or 9 x 13. `reads` says
    # whether a text has some.
    class SizesField < TextField
      attr_writer :reads

      def wrong? = @reads&.call(text) == false
    end

    # A field for a number, which somebody types as they write it: 2, 1.5, 1 1/2, or $40. With a
    # `unit`, it also takes another one for the same thing, such as 8 oz where it counts lb.
    class NumberField < TextField
      attr_reader :unit

      def unit=(unit)
        @unit = unit
        show_whether_wrong
      end

      def self.numbered(**, &) = typed("", **, &)
      # One with a text that a form has for a number.
      def self.typed(text, width: 80, **, &) = with(text, width:, **, &).tap { |field| field.alignment = Step::NSTextAlignmentRight }

      # The number, or nil while the field is empty, or has something else.
      def number = Typed.number(text, unit)
      def wrong? = !text.empty? && number.nil?
      def number=(number)
        self.text = Typed.write(number)
      end
    end
  end
end
