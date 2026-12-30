# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A window to fill in a new order. The book of orders has nothing of it until somebody
    # takes the order, so whoever closes the window leaves nothing behind.
    class NewOrderWindow < Step::NSObject
      adopt :NSWindowDelegate, :NSMenuItemValidation

      attr_reader :form, :cake

      # `drafting` is a Drafting.
      def initialize(office, drafting)
        super()
        @office = office
        @drafting = drafting
        @cake = CakeView.showing(drafting)
        @form = OrderForm.new(drafting)
        drafting.watch { |_what| refresh if @window }
      end

      # Blocks that each make a part of the window, for who makes it ahead.
      def parts = [*form.first_parts, -> { window }]
      def window = @window || make_window

      # Begins an order with what somebody chose already, as House#draft has it.
      def fill_in(**begun)
        @drafting.begin_with(**begun)
        window.center
        self
      end

      def draft = @drafting.form
      def window_will_return_undo_manager(_window) = @drafting.history.manager

      # The command that moves on an order that is in the book takes this one.
      def advance_order(_sender)
        # Whoever takes it by a key can be typing still. The order waits once for them to see what that brings.
        warnings = finish_typing
        return form.wait_for(warnings, format(draft.waits, Named[:orders, :take_order])) if warnings.any?

        # The name that somebody typed last counts only once they are done, so the button is on.
        return Step.ns_beep if @drafting.photo.coming
        return ask_for_name unless draft.complete

        controller, written = @drafting.filling
        controller.write_down
        window.close
        @office.main_window.show_taken(written.written)
      end

      def leave(sender) = window.perform_close(sender)
      def show_fonts(sender) = form.show_fonts(sender)
      def show_order_page(sender) = form.show_page(sender.title)
      def zoom_in(_sender) = cake.zoom(1.25)
      def zoom_out(_sender) = cake.zoom(0.8)
      def zoom_to_fit(_sender) = cake.fit

      # Asks only when somebody would lose what they filled in.
      def window_should_close(_window)
        warnings = finish_typing
        ask(warnings) if draft.changed
        !draft.changed
      end

      def window_will_close(_notification)
        # Nobody is left to take the order that it was for.
        @drafting.controller.stop_photo
        @office.closed(self)
      end

      def validate_menu_item(item)
        return true unless item.action == "advanceOrder:"

        item.title = Named[:orders, :take_order]
        !@drafting.photo.coming
      end

      private

      def make_window
        @take = Build.button(Named[:orders, :take_order], self, "advanceOrder:")
        @take.bezel_color = Step::NSColor.control_accent_color
        @take.tool_tip = "⌘↩"
        @needs = Build.note(draft.lacks)
        foot = Build.row(@needs, Build.space, Build.button(Named[:common, :cancel], self, :leave), @take)
        @window = window = Build.window(CakeScroll.beside(cake, form, foot:), size: Step::CGSize[820, 600])
        window.autorecalculates_key_view_loop = true
        window.delegate = self
        window.title = Named[:orders, :new_order]
        refresh
        window
      end

      # What somebody still types goes into the draft. Gives the warnings that nobody could see before.
      def finish_typing
        before = @drafting.page.warnings
        window.make_first_responder(nil)
        @drafting.page.warnings - before
      end

      def ask_for_name
        Step.ns_beep
        form.focus
      end

      def ask(warnings)
        alert = MacOS.alert(Named[:orders, :this_order_isnt_in_the_book], [draft.about_losing, *warnings].join("\n\n"))
        choices = { Named[:common, :cancel] => -> {}, Named[:orders, :discard] => -> { window.close } }
        choices = { Named[:orders, :take_order] => -> { advance_order(nil) }, **choices } if draft.complete
        choices.each_key { |title| alert.add_button_with_title(title) }
        alert.buttons.last_object.has_destructive_action = true
        alert.begin_sheet_modal_for_window(window) { |response| choices.values.fetch(response - Step::NSAlertFirstButtonReturn).call if response >= Step::NSAlertFirstButtonReturn }
      end

      def refresh
        shown = draft
        window.subtitle = shown.name
        window.document_edited = shown.changed
        # It says why nobody can take the order yet.
        @needs.string_value = shown.lacks
        @needs.hidden = shown.complete
        @take.enabled = !@drafting.photo.coming
      end
    end
  end
end
