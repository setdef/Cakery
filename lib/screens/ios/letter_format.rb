# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_view"

module Bakery
  module IOS
    # The system's panel for the format of text, for the letters that somebody selected in the message
    # on a cake, or for all of them when none are. Each choice goes into the draft at once, so the cake
    # shows it above the panel.
    class LetterFormat < C::NSObject
      adopt :UITextFormattingViewControllerDelegate, :UIPopoverPresentationControllerDelegate

      # How much larger or smaller one step is.
      STEP = 1.25
      # The size in points that the panel is told of, for letters as large as the rest.
      POINTS = 18.0
      # What the panel offers, each with the style that it adds to those that letters have. Plain takes them
      # all away. The system's own choice of styles would strike letters through too, which nobody pipes on a
      # cake. On an iPhone, the panel's row has room for these four, and hints at no more.
      STYLES = { plain: nil, bold: "bold", italic: "italic", underline: "underline" }.freeze
      # The one height of the panel's sheet, which LetterFormat.height gives.
      HEIGHT = "look"
      # How much of the height that a sheet can have the panel takes on an iPhone held sideways. The
      # system's half is all of it there, and would cover the cake. With less than this, the panel's title
      # is drawn over its styles (iOS 27.2.1).
      LOW = 0.6
      SIZES = { C::UITextFormattingViewControllerIncreaseFontSizeChangeType => STEP, C::UITextFormattingViewControllerDecreaseFontSizeChangeType => 1 / STEP }.to_h { |type, times| [type.to_s, times] }.freeze

      # `controller` and `draft` are those of a form, `writing` the CakeWriting that has the message, `sheet` what the panel shows
      # over, and `sight` the MessageInSight there. The block hears of each change.
      def initialize(controller, draft, writing, sheet, sight, &changed)
        super()
        @controller = controller
        @draft = draft
        @writing = C::WeakRef.new(writing)
        @sheet = C::WeakRef.new(sheet)
        @sight = sight
        @changed = changed
      end

      # Gives the height of the panel's sheet, and is made here, since a block holds whatever made it.
      def self.height
        lambda do |context|
          next context.maximum_detent_value * LOW if context.container_trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact

          C::UISheetPresentationControllerDetent.medium_detent.resolved_value_in_context(context)
        end
      end

      def open
        @range = chosen
        @selected = @writing.text.selected_range
        return if @range.last.zero?

        @chosen = nil
        @typing = @writing.text.first_responder?
        panel = C::UITextFormattingViewController.alloc.init_with_configuration(configuration)
        panel.delegate = self
        panel.formatting_descriptor = descriptor
        panel.modal_presentation_style = C::UIModalPresentationPopover
        panel.popover_presentation_controller.tap do |popover|
          popover.source_view = @writing.text
          popover.delegate = self
          # On an iPhone, the panel is a sheet, and the cake above it stays as bright as it was.
          popover.adaptive_sheet_presentation_controller.tap do |sheet|
            # Held sideways, a sheet takes the whole screen unless it is attached to the bottom edge.
            sheet.prefers_edge_attached_in_compact_height = true
            sheet.detents = [C::UISheetPresentationControllerDetent.custom_detent_with_identifier(HEIGHT, resolver: LetterFormat.height)]
            sheet.largest_undimmed_detent_identifier = HEIGHT
          end
        end
        @writing.stay_close = true
        @sight.make_way
        # The keyboard would cover the panel.
        @writing.text.resign_first_responder
        # Where the panel is, is known once it is there.
        @sheet.present_view_controller(panel, animated: true, completion: -> { @sight.panel = panel })
      end

      # Has the letters in a style, or takes it off when all of them have it.
      def switch(name)
        from, size = chosen
        had = letters(from, size)
        @controller.style_letters(from, size, name, !had.all?(&:"#{name}?")) unless had.empty?
        @changed&.call
      end

      def text_formatting_view_controller(panel, did_change_value:)
        change(did_change_value)
        panel.formatting_descriptor = descriptor
      end

      def text_formatting_did_finish(panel) = panel.dismiss_view_controller_animated(true, completion: nil).then { done }
      # Somebody put the panel away by a swipe or a tap beside it.
      def presentation_controller_did_dismiss(_controller) = done
      def let_go = @changed = nil

      # What the panel offers: a style, a size beside the others, and a color.
      def configuration
        keys = [C::UITextFormattingViewControllerFormattingStylesComponentKey, C::UITextFormattingViewControllerFontSizeComponentKey, C::UITextFormattingViewControllerTextColorComponentKey]
        parts = keys.map { |key| C::UITextFormattingViewControllerComponent.alloc.init_with_component_key(key, preferred_size: C::UITextFormattingViewControllerComponentSizeLarge) }
        made = C::UITextFormattingViewControllerConfiguration.alloc.init_with_groups(parts.map { |part| C::UITextFormattingViewControllerComponentGroup.alloc.init_with_components([part]) })
        made.formatting_styles = STYLES.map { |key, name| C::UITextFormattingViewControllerFormattingStyle.alloc.init_with_style_key(key.to_s, title: Named[:cakes, key], attributes: example(name)) }
        made
      end

      private

      # Some letters of the message, each a Piece.
      def letters(from, size)
        @controller.look_at_letters(from, size)
        @draft.letters
      end

      # The letters that somebody selected, or all of them. The order keeps no space before a message.
      def chosen
        text = @writing.text
        range = text.selected_range
        return [0, text.text_storage.length] if range.length.zero?

        [[range.location - text.text.to_s[/\A\s*/].to_s.size, 0].max, range.length]
      end

      def change(value)
        from, size = @range
        type = value.change_type.to_s
        if type == C::UITextFormattingViewControllerFormattingStyleChangeType.to_s then style(from, size, @chosen = value.formatting_style_key.to_s)
        elsif SIZES.key?(type) then letters(from, size).first&.then { |piece| @controller.size_letters(from, size, piece.size * SIZES.fetch(type)) }
        elsif type == C::UITextFormattingViewControllerTextColorChangeType.to_s then @controller.color_letters(from, size, value.color && Kit.amounts(value.color))
        end
        @changed&.call
      end

      def style(from, size, title)
        name = STYLES.fetch(title.to_sym)
        name ? @controller.style_letters(from, size, name, true) : STYLES.values.compact.each { |one| @controller.style_letters(from, size, one, false) }
      end

      # How the title of a style looks in the panel.
      def example(name)
        font = C::UIFont.preferred_font_for_text_style(C::UIFontTextStyleBody)
        traits = { "bold" => Letters::BOLD, "italic" => Letters::ITALIC }.fetch(name, 0)
        made = font.font_descriptor.font_descriptor_with_symbolic_traits(traits)
        { C::NSFontAttributeName => made ? C::UIFont.font_with_descriptor(made, size: 0.0) : font, C::NSUnderlineStyleAttributeName => name == "underline" ? C::NSUnderlineStyleSingle : 0 }
      end

      # How the letters look now, for the panel to show.
      def descriptor
        pieces = letters(*@range)
        text = LETTERS.of(@draft.look, POINTS, pieces)
        now = C::UITextFormattingViewControllerFormattingDescriptor.alloc.init_with_string(text, range: C::NSRange[0, text.length])
        now.formatting_style_key = marked(pieces)
        now
      end

      # The one style that the panel can mark, of those that all of the letters have: what somebody chose
      # last, so that they see that it counts.
      def marked(pieces)
        all = STYLES.values.compact.select { |name| pieces.all?(&:"#{name}?") }
        return all.include?(@chosen) ? @chosen : all.first if all.any?

        "plain" if pieces.none? { |piece| piece.bold? || piece.italic? || piece.underline? }
      end

      def done
        @writing.stay_close = false
        @writing.write if @typing
        @writing.text.selected_range = @selected
        @sight.panel = nil
      end
    end
  end
end
