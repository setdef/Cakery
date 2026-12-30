# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What the bakery takes of a contact, with contacts that this test makes. It asks for no one's.
require "minitest/autorun"
require_relative "../lib/screens/apple/contact_card"
require_relative "nothing_unheard"

class ContactCardTest < Minitest::Test
  def contact(given: "", family: "", organization: "", numbers: {})
    Step::CNMutableContact.new.tap do |contact|
      contact.given_name = given
      contact.family_name = family
      contact.organization_name = organization
      contact.phone_numbers = numbers.map { |label, number| Step::CNLabeledValue.labeled_value_with_label(label, value: Step::CNPhoneNumber.phone_number_with_string_value(number)) }
    end
  end

  def test_a_person_has_their_name_and_each_number_with_what_it_is_called
    one = contact(given: "Ansel", family: "Birch", numbers: { Step::CNLabelPhoneNumberMobile => "555-0199", Step::CNLabelHome => "555-0177" })

    assert_equal "Ansel Birch", Bakery::ContactCard.name(one)
    assert_equal [%w[mobile 555-0199], %w[home 555-0177]], Bakery::ContactCard.numbers(one)
  end

  def test_a_company_has_its_name_and_a_number_without_a_label_is_one
    one = contact(organization: "Birch Flowers", numbers: { nil => "555-0199" })
    one.contact_type = Step::CNContactTypeOrganization

    assert_equal ["Birch Flowers", [["", "555-0199"]]], [Bakery::ContactCard.name(one), Bakery::ContactCard.numbers(one)]
  end

  def test_somebody_with_neither_has_neither
    assert_equal ["", []], [Bakery::ContactCard.name(contact), Bakery::ContactCard.numbers(contact)]
  end
end
