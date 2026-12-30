# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # The message in a row of its own.
    class MessageField < C::UITextField
      def input_accessory_view_controller = @greetings ||= Greetings.for(self)
    end

    # The bar above the keyboard, where somebody types the message for a cake. It has the greetings that
    # most cakes have, and a button that pastes what the customer sent.
    class Greetings < C::UIInputViewController
      GREETINGS = %i[happy_birthday congratulations thank_you].freeze

      attr_accessor :field

      def self.for(field) = new.tap { |bar| bar.field = C::WeakRef.new(field) }

      def view_did_load
        super
        input_view.allows_self_sizing = true
        input_view.translates_autoresizing_mask_into_constraints = false
        scroll = Kit.size(C::UIScrollView.new, height: 52.0)
        scroll.shows_horizontal_scroll_indicator = false
        Kit.fill(input_view, scroll)
        row = Kit.row([paste, *format_button, *GREETINGS.map { |greeting| button(Named[:cakes, greeting]) }])
        Kit.fill(scroll, row, scroll.content_layout_guide, margin: 8.0)
        row.height_anchor.constraint_equal_to_anchor(scroll.frame_layout_guide.height_anchor, constant: -16.0).active = true
      end

      private

      # What leads to the format, where the view has one.
      def format_button
        letters = field.__getobj__
        return [] unless letters.is_a?(CakeWriting::Letters)

        look = C::UIButtonConfiguration.gray_button_configuration
        look.image = Kit.symbol("textformat")
        look.corner_style = C::UIButtonConfigurationCornerStyleCapsule
        button = Kit.on_change(C::UIButton.button_with_configuration(look, primary_action: nil), C::UIControlEventPrimaryActionTriggered, &Greetings.formatting(field))
        button.accessibility_label = Named[:cakes, :format]
        [button]
      end

      # Made here, since a block holds whatever made it.
      def self.formatting(field) = ->(_action) { field.format }
      def self.typing(bar, greeting) = ->(_action) { bar.text_document_proxy.insert_text("#{greeting} ") }

      # iOS asks nobody for leave when somebody taps this button of its own.
      def paste
        look = C::UIPasteControlConfiguration.new
        look.display_mode = C::UIPasteControlDisplayModeIconAndLabel
        look.corner_style = C::UIButtonConfigurationCornerStyleCapsule
        control = C::UIPasteControl.alloc.init_with_configuration(look)
        control.target = field.__getobj__
        control
      end

      # Types the greeting, as the keyboard would.
      def button(greeting)
        look = C::UIButtonConfiguration.gray_button_configuration
        look.title = greeting
        look.corner_style = C::UIButtonConfigurationCornerStyleCapsule
        Kit.on_change(C::UIButton.button_with_configuration(look, primary_action: nil), C::UIControlEventPrimaryActionTriggered, &Greetings.typing(C::WeakRef.new(self), greeting))
      end
    end
  end
end
