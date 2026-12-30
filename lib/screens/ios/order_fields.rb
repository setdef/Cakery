# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_fields"
require_relative "customer_fields"
require_relative "photo_row"
require_relative "text_area"

module Bakery
  module IOS
    # The fields of an order's sheet, in sections, and what each changes in the draft.
    class OrderFields < CakeFields
      include CustomerRows

      def initialize(house, filling, sheet)
        super
        follow
      end

      def show(table)
        super
        # Done is off meanwhile, so the sheet says why beside it.
        @sheet.navigation_item.subtitle = Kit.looked(@parts.fetch(:photo)).coming ? @draft.lacks : nil
      end

      def let_go
        # Nobody is left to take the order that it was for.
        @controller.stop_photo
        super
      end

      private

      # A photo can arrive while nobody does anything. The block is made here, since one made where the
      # sheet is a variable would hold that, and the draft leads there from the block of each control.
      def follow = @controller.watch { @sheet&.show }

      def sections = { Named[:orders, :customer] => [from_contacts, name, phone, allergies, no_allergies], **cake, Named[:orders, :pickup] => [pickup, rush, discount, paid], Named[:orders, :photo] => [photo], Named[:orders, :notes] => [notes] }
      def warnings = { Named[:orders, :customer] => @draft.warnings, Named[:orders, :cake] => [*@draft.anew] }
      # It costs the first cake.
      def seeks?(title) = title == Named[:orders, :cake]

      # The picker of the contacts is loaded once somebody asks for it, since few orders come
      # from there.
      def from_contacts
        button = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)
        button.set_title(Named[:orders, :choose_from_contacts], for_state: C::UIControlStateNormal)
        Field.new(Named[:orders, :choose_from_contacts], button, show: ->(_draft, _button) {}, event: C::UIControlEventPrimaryActionTriggered, wide: true) { |_button| choose_contact }
      end

      def choose_contact
        require_relative "contact_choice"
        # What somebody is still typing counts too.
        @sheet.view.end_editing(true)
        # It is kept, since the picker has no more than a weak reference to it.
        @contacts = ContactPicking.new(@sheet, @parts.fetch(:contact)) { |&step| change(&step) }
        @contacts.show
      rescue LoadError
        Kit.tell(@sheet, Named[:orders, :there_is_no_picker_for_contacts], Named[:orders, :type_the_name_and_the_number])
      end

      # The name, with those who have ordered before and have such a name, since two people
      # can have one name, and one person should not be in the book twice.
      def name
        input = name_field
        pick = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration.tap { |look| look.image = Kit.symbol("person.crop.circle") }, primary_action: nil)
        pick.shows_menu_as_primary_action = true
        pick.accessibility_label = Named[:orders, :customers_who_ordered_before]
        input.right_view = pick
        field = text(Named[:orders, :name], C::UIKeyboardTypeDefault, ->(draft) { draft.name.tap { offer(pick, input) } }, input) { |name| @controller.name(name) }
        input.clear_button_mode = C::UITextFieldViewModeNever
        field
      end

      # Puts on a button those whose name has what somebody typed, up to eight of them.
      def offer(button, field)
        fitting = Kit.looked(@parts.fetch(:fitting)).customers
        # Without anybody to offer, the name has the room.
        field.right_view_mode = fitting.empty? ? C::UITextFieldViewModeNever : C::UITextFieldViewModeAlways
        button.menu = Kit.menu(Named[:orders, :ordered_before], regulars(fitting, C::WeakRef.new(field)))
      end

      # Made here, where the button isn't, since UIKit has the blocks of its menu.
      def regulars(fitting, field)
        fitting.map do |one|
          Kit.action(one.label) do
            change { @controller.choose_customer(one.id) }
            field.text = one.name
          end
        end
      end

      def pickup
        picker = C::UIDatePicker.new
        picker.preferred_date_picker_style = C::UIDatePickerStyleCompact
        show = lambda do |draft, control|
          control.date = Kit.date(draft.pickup)
          # The largest text leaves the control no room for the whole date.
          Kit.looked(@parts.fetch(:order)).line.pickup if Kit.large_text?(@sheet)
        end
        field(Named[:orders, :when], picker, show) { |control| @controller.pickup(Kit.time(control.date)) }
      end

      def photo = PhotoRow.new(@controller, @parts.fetch(:photo), -> { @sheet }) { |&step| change(&step) }

      # Nobody may take an empty field for that.
      def no_allergies = switch(Named[:orders, :asked_and_has_none], ->(draft) { draft.allergy_free }) { |free| @controller.allergy_free(free) }
      def rush = switch(Named[:orders, :rush], ->(draft) { draft.rush }) { |rush| @controller.rush(rush) }
      # It counts once somebody leaves the field, which then shows what became of it.
      def discount
        show = lambda do |draft, control|
          control.text = draft.discount unless control.editing?
          nil
        end
        field(Named[:orders, :discount_in_dollars], Kit.number_field(C::UIKeyboardTypeDecimalPad), show, event: C::UIControlEventEditingDidEnd) { |control| @controller.discount(control.text) }
      end

      def paid = switch(Named[:orders, :paid], ->(draft) { draft.paid }) { |paid| @controller.paid(paid) }

      def notes = Field.new(Named[:orders, :notes], TextArea.with(@draft.notes) { |words| change { @controller.notes(words) } }, show: ->(_draft, _view) {}, wide: true)

      def switch(title, read, &change)
        field(title, C::UISwitch.new, ->(draft, control) { control.set_on(read.call(draft), animated: Kit.motion?) }) { |control| change.call(control.on?) }
      end
    end
  end
end
