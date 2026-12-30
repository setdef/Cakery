# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_writing"
require_relative "draft_fields"
require_relative "font_choice"
require_relative "letter_format"
require_relative "message_field"
require_relative "message_in_sight"
require_relative "piping_row"
require_relative "steppers"

module Bakery
  module IOS
    # The fields for what a cake is like, under a picture of it.
    class CakeFields < DraftFields
      def picture
        @picture ||= CakeWriting.of(@draft.look, saying: ->(message) { saying(message) }) { |message| change { @controller.message(message) } }.tap do |picture|
          picture.frame = C::CGRect[0, 0, 0, 180]
          @sight = picture.sight = MessageInSight.new(picture, @sheet)
          @format = picture.format = LetterFormat.new(@controller, @draft, picture, @sheet, @sight) { @sheet&.show }
        end
      end

      def show(table)
        super
        picture.show(@draft.look)
        @sight.look
      end

      def let_go
        picture.let_go
        @format.let_go
        @sight.let_go
        super
      end

      def scroll_view_will_begin_dragging(_table) = @sight.forget

      private

      # The cake with a message that somebody is still typing.
      def saying(message)
        @controller.look_saying(message)
        @draft.saying
      end

      # What takes another cake, and what doesn't.
      def cake = { Named[:cakes, :cake] => [tiers, sizes, flavors, shape], Named[:cakes, :decoration] => [message, font, icing, piping] }

      def message = text(Named[:cakes, :message_on_the_cake], C::UIKeyboardTypeDefault, ->(draft) { draft.message }, MessageField.new) { |message| @controller.message(message) }

      # The font's name in the font itself.
      def font
        @fonts = FontChoice.new { |font| change { @controller.font(font) } }
        button = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)
        show = lambda do |draft, control|
          font = C::UIFont.font_with_name(draft.font, size: 17.0) || C::UIFont.system_font_of_size(17.0)
          font = C::UIFontMetrics.default_metrics.scaled_font_for_font(font)
          control.set_attributed_title(C::NSAttributedString.alloc.init_with_string(font.family_name, attributes: { C::NSFontAttributeName => font }), for_state: C::UIControlStateNormal)
        end
        Field.new(Named[:cakes, :font], button, show:, event: C::UIControlEventPrimaryActionTriggered) { |_button| @fonts.show(from: @sheet, now: @draft.font) }
      end

      # A flavor that the bakery lacks begins with its name. The order then says what nobody has
      # written down of it.
      def flavors = some(Named[:cakes, :flavors], :flavors, Named[:cakes, :add_flavor]) { Kit.ask_words(@sheet, Named[:cakes, :new_flavor], Named[:cakes, :write_down_what_goes_into_it]) { |name| change { add_flavor(name) } } }

      def add_flavor(name)
        controller, recipe = @house.recipe(name:)
        controller.look
        return Kit.tell(@sheet, Named[:cakes, :not_yet], recipe.trouble) if recipe.trouble

        controller.write_down
        @controller.add_flavor(recipe.written)
      end

      # Each step of these has its price.
      def tiers = steps(Named[:cakes, :tiers], 1, @draft.most_tiers, ->(draft) { [draft.tiers, draft.tiers_and_price] }) { |tiers| @controller.step_tiers(tiers) }
      def piping = PipingRow.new(@draft, @sheet) { |piping| change { @controller.piping(piping) } }

      # The size of each tier, which counts as soon as the text says some.
      def sizes
        input = Kit.size(Kit.text_field(Named[:cakes, :such_as_sizes], C::UIKeyboardTypeNumbersAndPunctuation), width: 150.0)
        input.clear_button_mode = C::UITextFieldViewModeNever
        input.autocorrection_type = C::UITextAutocorrectionTypeNo
        show = lambda do |draft, control|
          control.text = draft.sizes unless control.editing?
          @controller.check_sizes(control.text)
          control.text_color = draft.sizes_fit ? C::UIColor.label_color : C::UIColor.system_red_color
          Named[:cakes, :from_the_top_in_inches]
        end
        field(Named[:cakes, :sizes], input, show, event: C::UIControlEventEditingChanged) { |control| @controller.sizes(control.text) }
      end

      # A number that somebody changes by one at a time, with what it is and costs.
      def steps(title, lowest, highest, read, &change)
        stepper = Steppers.take(lowest, highest)
        show = lambda do |draft, control|
          control.value, words = read.call(draft)
          words
        end
        field(title, stepper, show) { |control| change.call(control.value.to_i) }
      end

      # The shapes that this bakery has, and any other by its name.
      def shape
        button = Kit.choosing
        Field.new(Named[:cakes, :shape], button, show: lambda do |draft, control|
          control.set_title(draft.shape, for_state: C::UIControlStateNormal)
          control.menu = shapes
          nil
        end)
      end

      # Made here, where the button isn't, since UIKit has the blocks of its menu.
      def shapes = Kit.menu("", [*@draft.shapes.map { |shape| shape_action(shape) }, another_shape])
      def shape_action(shape) = Kit.action(shape, chosen: shape == @draft.shape) { change { @controller.shape(shape) } }
      def another_shape = Kit.action(Named[:cakes, :other]) { Kit.ask_words(@sheet, Named[:cakes, :shape_of_the_cake], Named[:cakes, :such_as_petal_or_number_7]) { |shape| change { @controller.shape(shape) } } }

      def icing
        well = C::UIColorWell.new
        well.supports_alpha = false
        well.title = Named[:cakes, :icing]
        field(Named[:cakes, :icing], well, ->(draft, control) { control.selected_color = Kit.color(draft.icing) }) { |control| @controller.icing(Kit.amounts(control.selected_color)) }
      end
    end
  end
end
