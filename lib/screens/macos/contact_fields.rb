# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "safekeeping"
require_relative "../apple/contact_card"

Step.framework("ContactsUI")

module Bakery
  module MacOS
    # A button that takes a customer from the contacts, with the system's own popover, and the
    # questions about them.
    class ContactFields < Step::NSObject
      adopt :CNContactPickerDelegate

      attr_reader :view

      # `subject` has the `filling` to change, and `ask` puts a question as Safekeeping::ASK does.
      def initialize(subject, ask: ASK)
        super()
        @subject = subject
        @ask = ask
        @view = Build.button(Named[:customers, :choose], self, :choose_contact)
        view.accessibility_label = Named[:customers, :choose_from_contacts]
      end

      def show(form)
        view.enabled = form&.editable || false
      end

      def choose_contact(_sender)
        parts = @subject.filling&.last or return
        window = view.window or return
        # What somebody is still typing counts too.
        window.make_first_responder(nil)
        return tell_where_to_allow if refused?

        @contact = parts.fetch(:contact)
        # It is kept, since nothing else holds it while its popover is open.
        @picker = Step::CNContactPicker.new
        @picker.delegate = self
        @picker.show_relative_to_rect(view.bounds, of_view: view, preferred_edge: Step::NSRectEdgeMaxY)
      end

      def contact_picker(_picker, did_select_contact:)
        controller, question = @contact
        return unless controller && question

        contact = did_select_contact
        controller.take(ContactCard.name(contact), ContactCard.numbers(contact))
        # The popover closes before a question comes over it.
        Step::NSTimer.scheduled_timer_with_time_interval(0, repeats: false) { |_timer| settle(controller, question) }
      end

      private

      def refused?
        status = Step::CNContactStore.authorization_status_for_entity_type(Step::CNEntityTypeContacts)
        [Step::CNAuthorizationStatusDenied, Step::CNAuthorizationStatusRestricted].include?(status)
      end

      def tell_where_to_allow = @ask.call(Named[:customers, :the_bakery_may_not_see_your], Named[:customers, :allow_it_in_system_settings], Named[:common, :ok])

      # Asks what there is to ask, and leaves the order as it is when somebody cancels.
      def settle(controller, question)
        while question.title
          place = @ask.call(question.title, question.text, *question.choices, Named[:common, :cancel])
          return if place.nil? || place >= question.choices.size

          controller.answer(place)
        end
      end
    end
  end
end
