# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"
require_relative "../apple/contact_card"

Step.framework("ContactsUI")

module Bakery
  module IOS
    # Takes a customer from the contacts, with the system's picker, which needs no leave: the app
    # gets the one person whom somebody chooses there, and sees no other. What to ask about them
    # is asked here.
    class ContactPicking < C::NSObject
      adopt :CNContactPickerDelegate

      # How often it looks whether the picker is gone, in seconds.
      SOON = 0.05

      # `screen` is what the picker goes over, and `contact` the controller and the view model for the choice. The block
      # changes the draft, and has the sheet show that.
      def initialize(screen, contact, &change)
        super()
        @screen = screen
        @controller, @question = contact
        @change = change
      end

      # Somebody with one number, or none, is taken at a tap. Somebody with several has their
      # card open, to tap one of them.
      def show
        picker = C::CNContactPickerViewController.new
        picker.displayed_property_keys = [C::CNContactPhoneNumbersKey]
        picker.predicate_for_selection_of_contact = C::NSPredicate.predicate_with_format("phoneNumbers.@count <= 1", argument_array: [])
        picker.delegate = self
        @screen.present_view_controller(picker, animated: true, completion: nil)
      end

      def contact_picker(_picker, did_select_contact: nil, did_select_contact_property: nil)
        contact = did_select_contact || did_select_contact_property.contact
        numbers = if did_select_contact_property
                    [ContactCard.number(did_select_contact_property.label, did_select_contact_property.value)]
                  else
                    ContactCard.numbers(contact)
                  end
        @change.call { @controller.take(ContactCard.name(contact), numbers) }
        ask
      end

      private

      # A question comes once the picker is gone, since UIKit shows nothing over a screen that
      # is leaving.
      def ask
        question = @question
        return unless question.title
        return C::NSTimer.scheduled_timer_with_time_interval(SOON, repeats: false) { |_timer| ask } if @screen.presented_view_controller

        text = question.text unless question.text.empty?
        @screen.present_view_controller(Kit.question(question.title, text, *answers(question), Kit.leaving(Named[:customers, :cancel])), animated: true, completion: nil)
      end

      # Made here, since a block holds the variables of the method that made it, and UIKit has each as long
      # as the question.
      def answers(question) = question.choices.each_with_index.map { |choice, place| Kit.choice(choice) { answer(place) } }

      def answer(place)
        @change.call { @controller.answer(place) }
        ask
      end
    end
  end
end
