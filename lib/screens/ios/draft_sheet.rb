# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # A sheet to fill in a draft, such as an order. Nothing of it is in the book before somebody
    # is done, and whoever pulls it away is asked first when that would lose something.
    class DraftSheet < C::UITableViewController
      adopt :UIAdaptivePresentationControllerDelegate

      # `house` is a House, `filling` a form from there, with its controller and its parts, and `kind` the DraftFields for it. `help` is a
      # Helping, or nil.
      attr_accessor :house, :filling, :kind, :help

      # The sheet, in the navigation controller that has its buttons.
      def self.for(house, filling, kind, help = nil)
        sheet = alloc.init_with_style(C::UITableViewStyleInsetGrouped)
        sheet.house = house
        sheet.filling = filling
        sheet.kind = kind
        sheet.help = help
        bar = C::UINavigationController.alloc.init_with_root_view_controller(sheet)
        bar.presentation_controller.delegate = sheet
        bar
      end

      # What somebody filled in, as it stands.
      def draft = Kit.looked(filling)

      def view_did_load
        super
        self.title = draft.title
        @cancel = C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemCancel, target: self, action: :cancel)
        @done = C::UIBarButtonItem.alloc.init_with_bar_button_system_item(C::UIBarButtonSystemItemDone, target: self, action: :done)
        navigation_item.left_bar_button_items = [@cancel, *Kit.help_button(help)]
        navigation_item.right_bar_button_item = @done
        table_view.keyboard_dismiss_mode = C::UIScrollViewKeyboardDismissModeInteractive
        @fields = kind.new(house, filling, self)
        table_view.table_header_view = @fields.picture
        table_view.data_source = @fields
        table_view.delegate = @fields
        Kit.follow_text_size(self, :show_again)
        register_for_trait_changes([C::UITraitVerticalSizeClass], with_action: :show_again)
        show
      end

      # The views in the sheet have the new size a moment later than the sheet.
      def show_again = C.on_main_async { show }

      # Shows the draft as it stands, after each change of it.
      def show
        @fields.show(table_view)
        shown = draft
        @done.enabled = shown.complete
        self.modal_in_presentation = shown.changed
      end

      def view_did_disappear(animated)
        super
        @fields.let_go if navigation_controller.nil? || navigation_controller.being_dismissed?
      end

      def done(_sender)
        # What somebody is still typing counts too.
        view.end_editing(true)
        return if @fields.warn_first?(table_view)

        filling.first.write_down
        dismiss_view_controller_animated(true, completion: nil)
      end

      def cancel(_sender) = draft.changed ? ask : dismiss_view_controller_animated(true, completion: nil)

      # Somebody pulled the sheet, and it stayed since there is something to lose.
      def presentation_controller_did_attempt_to_dismiss(_controller) = ask

      private

      def ask
        shown = draft
        Kit.ask(shown.question, @cancel, self, Named[:orders, :keep_editing],
          Kit.choice(shown.discard, destructive: true) { dismiss_view_controller_animated(true, completion: nil) })
      end
    end
  end
end
