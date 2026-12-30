# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

Step.framework("Contacts")

module Bakery
  # What the bakery takes of a CNContact that somebody chose: what they are called, and each of
  # their numbers with what it is called there. It reads nothing else of them.
  module ContactCard
    # A person, or a company without one.
    def self.name(contact) = Step::CNContactFormatter.string_from_contact(contact, style: Step::CNContactFormatterStyleFullName).to_s

    def self.numbers(contact) = contact.phone_numbers.to_a.map { |one| number(one.label, one.value) }

    # A CNPhoneNumber with its label, which can be nil, in the words of the system.
    def self.number(label, number) = [label ? Step::CNLabeledValue.localized_string_for_label(label).to_s : "", number.string_value.to_s]
  end
end
