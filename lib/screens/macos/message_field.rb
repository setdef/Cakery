# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Where somebody types the message for a cake, and gives words of it a look with the panels for
    # fonts and colors.
    class MessageField < TextField
      POINTS = 13.0

      # `fields` is the CakeFields that has it.
      def self.for(fields)
        field = new
        field.cell = MessageCell.alloc.init_text_cell("").tap { |cell| cell.fields = Step::WeakRef.new(fields) }
        field.editable = true
        field.selectable = true
        field.bezeled = true
        field.cell.scrollable = true
        field.cell.uses_single_line_mode = true
        field.allows_editing_text_attributes = true
        field.placeholder_string = Named[:cakes, :on_the_cake]
        Build.width(field, 180)
        field
      end

      # The message in its looks, but in the system's font and in one size, since a field is one line high.
      def self.dressed(cake)
        letters = cake.pieces.each_with_object(Step::NSMutableAttributedString.new) do |piece, string|
          string.append_attributed_string(Step::NSAttributedString.alloc.init_with_string(piece.words, attributes: LETTERS.look(cake, piece, POINTS / piece.size, "")))
        end
        letters.tap { LETTERS.put_on(letters, cake.icing) }
      end

      # Shows the message of a cake, and leaves alone what somebody selected in it.
      def show(cake)
        editor = current_editor
        editor.is_a?(MessageEditor) && editor.string.to_s == cake.message ? editor.dress(cake) : self.attributed_string_value = MessageField.dressed(cake)
      end

      # What somebody types looks as the letters before it.
      def text_did_change(notification)
        super
        current_editor.then { |editor| editor.dress_typed if editor.is_a?(MessageEditor) }
      end

      # The text has colors of its own.
      def show_whether_wrong = nil
    end

    # Gives the field its editor.
    class MessageCell < Step::NSTextFieldCell
      attr_accessor :fields

      def field_editor_for_view(_view)
        @editor ||= MessageEditor.new.tap do |editor|
          editor.field_editor = true
          editor.rich_text = true
          editor.uses_font_panel = true
          editor.fields = fields
        end
      end
    end

    # Edits the message, and gives the letters that somebody selected another look, or all of them
    # when none are. Each look is an act of its own, which the cake shows at once.
    class MessageEditor < Step::NSTextView
      # How large the letters are that the font panel speaks of, where a size of 1 is as large as the
      # rest of the message.
      SIZE = 18.0
      # How much larger or smaller one step is.
      STEP = 1.25
      KEYS = { "b" => :make_bold, "i" => :make_italic, "u" => :underline }.freeze

      attr_accessor :fields

      # A cake takes no list, no link, and no shadow.
      def valid_modes_for_font_panel(_panel) = Step::NSFontPanelModeMaskFace | Step::NSFontPanelModeMaskSize | Step::NSFontPanelModeMaskCollection | Step::NSFontPanelModeMaskUnderlineEffect
      # Whatever else a text on the pasteboard has stays behind.
      def paste(sender) = paste_as_plain_text(sender)

      def change_font(manager)
        paint do |controller, form, from, size, piece|
          before = font_of(form, piece)
          after = manager.convert_font(before)
          controller.font(after.family_name.to_s) unless after.family_name.to_s == before.family_name.to_s
          { "bold" => Letters::BOLD, "italic" => Letters::ITALIC }.each do |name, trait|
            has, had = [after, before].map { |font| font.font_descriptor.symbolic_traits.anybits?(trait) }
            controller.style_letters(from, size, name, has) unless has == had
          end
          controller.size_letters(from, size, after.point_size / SIZE) unless after.point_size == before.point_size
        end
      end

      def change_color(panel) = paint { |controller, _form, from, size| controller.color_letters(from, size, Build.amounts(panel.color)) }

      # The font panel's menu for lines under the text.
      def change_attributes(sender)
        paint do |controller, _form, from, size, piece|
          before = { Step::NSUnderlineStyleAttributeName => piece.underline? ? Step::NSUnderlineStyleSingle : 0 }
          controller.style_letters(from, size, "underline", sender.convert_attributes(before)[Step::NSUnderlineStyleAttributeName].to_i.positive?)
        end
      end

      def update_font_panel
        controller, form = filling
        return unless controller && form

        controller.look
        from, size = chosen
        fonts = letters(controller, form, from, size).map { |piece| font_of(form, piece) }
        Step::NSFontManager.shared_font_manager.set_selected_font(fonts.first, is_multiple: fonts.uniq.size > 1) if fonts.any?
      end

      # The commands of the Format menu.
      def make_bold(_sender) = switch("bold", &:bold?)
      def make_italic(_sender) = switch("italic", &:italic?)
      def underline(_sender) = switch("underline", &:underline?)
      def make_bigger(_sender) = grow(STEP)
      def make_smaller(_sender) = grow(1 / STEP)

      # Somebody who writes means these by the keys, whatever they do elsewhere in the office.
      def perform_key_equivalent(event)
        keys = event.modifier_flags & Step::NSEventModifierFlagDeviceIndependentFlagsMask
        act = KEYS[event.characters_ignoring_modifiers.to_s] if keys == Step::NSEventModifierFlagCommand && window&.first_responder == self
        return super unless act

        public_send(act, self)
        true
      end

      # Gives the letters the looks of a cake with the same message.
      def dress(cake)
        look = MessageField.dressed(cake)
        storage = text_storage
        return if storage.nil? || has_marked_text || storage.length != look.length

        storage.begin_editing
        look.enumerate_attributes_in_range(Step::NSRange[0, look.length], options: 0) { |attributes, range, _stop| storage.set_attributes(attributes, range:) }
        storage.end_editing
      end

      # In those that the message has as somebody types it.
      def dress_typed
        controller, form = filling
        return unless controller && form

        controller.look_saying(string.to_s)
        dress(form.saying)
      end

      private

      # AppKit asks an editor for the first things while it makes it, before that has its fields.
      def filling = fields&.filling

      # Some letters of the message, each a Piece.
      def letters(controller, form, from, size)
        controller.look_at_letters(from, size)
        form.letters
      end

      # The letters that somebody selected, or all of them.
      def chosen
        range = selected_range
        range.length.positive? ? [range.location, range.length] : [0, string.to_s.encode(Encoding::UTF_16LE).bytesize / 2]
      end

      # What somebody typed goes into the order first, since the look is for that.
      def paint
        controller, form = filling
        controller&.look
        return unless controller && form&.editable

        from, size = chosen
        controller.message(string.to_s)
        controller.look
        # The order keeps no space before a message.
        from = [from - string.to_s[/\A\s*/].to_s.size, 0].max
        piece = letters(controller, form, from, size).first or return
        yield controller, form, from, size, piece
        dress_typed
        update_font_panel
      end

      def switch(name, &had) = paint { |controller, form, from, size| controller.style_letters(from, size, name, !letters(controller, form, from, size).all?(&had)) }
      def grow(times) = paint { |controller, _form, from, size, piece| controller.size_letters(from, size, piece.size * times) }
      def font_of(form, piece) = LETTERS.look(form.look, piece, SIZE).fetch(Step::NSFontAttributeName)
    end
  end
end
