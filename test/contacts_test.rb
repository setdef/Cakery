# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# Somebody takes a customer from their contacts, with no screen and no Step.
require "minitest/autorun"
require_relative "filled_in"
require_relative "fake_history"
require_relative "held_to_signatures"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)

class ContactsTest < Minitest::Test
  def setup
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @records = Bakery::Sample.records(Date.new(2027, 3, 1), clock: @clock)
    @history = FakeHistory.new
    @house = Bakery::House.new(@records, history: @history, presenters: Bakery::Presenters::Mac.new)
    @known = @records.customers.all.find { |one| one.name == "Imogen Vale" }
  end

  def draft = @draft ||= FilledIn.new(@house.draft)
  def take(name, *numbers, into: draft) = into.take_contact(name, numbers.map { |number| ["mobile", number] })
  def asked(choice) = choice.last.then { |question| [question.title, question.choices] if question.title }
  def customer(of = draft) = [of.name, of.phone]

  def test_somebody_new_comes_with_name_and_number
    choice = take("Ansel Birch", "555-0199")

    assert_nil choice.last.title
    assert_equal ["Ansel Birch", "555-0199"], customer
  end

  def test_whoever_has_several_numbers_has_one_chosen
    choice = take("Ansel Birch", "555-0199", "555-0177")

    assert_equal ["Which number of Ansel Birch?", ["mobile: 555-0199", "mobile: 555-0177"]], asked(choice)
    assert_equal ["", ""], customer
    choice.first.answer(1)

    assert_nil choice.last.title
    assert_equal ["Ansel Birch", "555-0177"], customer
  end

  def test_whoever_has_no_number_takes_none_away
    draft.phone = "555-0123"
    take("Ansel Birch")

    assert_equal ["Ansel Birch", "555-0123"], customer
  end

  def test_a_customer_of_that_name_and_number_is_taken_with_their_allergies
    choice = take("imogen  vale", "+1 #{@known.phone}")

    assert_nil choice.last.title
    assert draft.customer == @known.id
    assert_equal @known.allergies.sort, draft.allergies.chosen.sort
  end

  def test_where_only_the_name_or_the_number_is_a_customer_s_somebody_says_who_it_is
    [["Imogen Vale", "555-0000"], ["Im", @known.phone]].each do |name, number|
      draft = FilledIn.new(@house.draft)
      choice = take(name, number, into: draft)

      assert_equal ["Is this Imogen Vale, #{@known.phone}, who ordered before?", ["Yes, the Same", "Somebody Else"]], asked(choice), name
      assert_equal ["", ""], customer(draft)
      choice.first.answer(0)

      assert_nil choice.last.title
      assert draft.customer == @known.id, name
    end
  end

  def test_somebody_else_of_that_name_stays_apart
    choice = take("Imogen Vale", "555-0000")
    choice.first.answer(1)

    assert_nil choice.last.title
    refute draft.customer == @known.id
    assert_equal ["Imogen Vale", "555-0000"], customer
  end

  def test_two_who_were_told_apart_are_both_asked_about
    other = FilledIn.new(@house.draft)
    take("Imogen Vale", "555-0000", into: other).first.answer(1)
    other.write_down
    title, choices = asked(take("Imogen Vale", "555-7777"))

    assert_equal ["Which Imogen Vale is this?", "Somebody Else"], [title, choices.last]
    assert_equal ["Imogen Vale, 555-0000", "Imogen Vale, #{@known.phone}"].sort, choices[0..-2].sort
  end

  def test_what_was_typed_and_differs_is_asked_about_once
    draft.name = "Anse"
    draft.phone = "555-0123"
    choice = take("Ansel Birch", "555-0199")

    assert_equal ["Replace what is there?", %w[Replace Keep]], asked(choice)
    assert_equal "Name: Anse becomes Ansel Birch.\nPhone: 555-0123 becomes 555-0199.", choice.last.text
    choice.first.answer(0)

    assert_equal ["Ansel Birch", "555-0199"], customer
  end

  def test_whoever_keeps_what_they_typed_has_only_the_empty_fields_filled
    draft.name = "Anse"
    take("Ansel Birch", "555-0199").first.answer(1)

    assert_equal ["Anse", "555-0199"], customer
  end

  def test_the_same_number_and_name_written_another_way_are_not_asked_about
    draft.name = "ansel birch"
    draft.phone = "(212) 555-0199"

    assert_nil take("Ansel Birch", "+1 212 555 0199").last.title
  end

  def test_an_allergy_that_somebody_typed_stays_as_the_order_goes_to_a_customer
    draft.allergies.add("kiwi")
    take(@known.name, @known.phone)

    assert_equal [*@known.allergies, "Kiwi"].sort, draft.allergies.chosen.sort
  end

  # The draft alone has such an allergy, so it would be gone with the customer whom it left.
  def test_an_allergy_typed_of_a_customer_whom_the_order_leaves_goes_with_the_order
    draft.choose_customer(@known.id)
    draft.allergies.add("kiwi")
    take("Ansel Birch", "555-0199").first.answer(0)

    assert_equal ["Ansel Birch", ["Kiwi"]], [draft.name, draft.allergies.chosen]
    assert_equal @known.allergies, @records.customers.all.find { |one| one.id == @known.id }.allergies
  end

  def test_an_order_in_the_book_goes_to_somebody_else_in_one_step
    id = @records.orders.all.find { |order| order.customer.name == "Tobias Marsh" }.id
    take("Ansel Birch", "555-0199", into: FilledIn.new(@house.form(id))).first.answer(0)

    assert_equal [["Ansel Birch", "555-0199"], ["Change of Customer"]], [customer(FilledIn.new(@house.form(id))), @history.acts.map(&:first)]
    assert(@records.customers.all.any? { |one| one.name == "Tobias Marsh" })
  end

  def test_nothing_happens_where_the_order_is_theirs_already
    id = @records.orders.all.find { |order| order.customer.id == @known.id }.id

    assert_nil take(@known.name, @known.phone, into: FilledIn.new(@house.form(id))).last.title
    assert_empty @history.acts
  end
end

class PhoneNumbersTest < Minitest::Test
  def same?(one, other) = Bakery::Phone.same?(one, other)

  def test_numbers_are_compared_by_their_digits_and_with_or_without_a_country_code
    assert same?("(212) 555-0101", "212.555.0101")
    assert same?("+1 212 555 0101", "212-555-0101")
    assert same?("1 212 555 0101", "212 555 0101")
    assert same?("+44 20 7946 0000", "020 7946 0000")
    assert same?("0044 20 7946 0000", "+442079460000")
  end

  def test_two_country_codes_that_differ_and_parts_of_numbers_are_not_the_same
    refute same?("+1 212 555 0101", "+44 212 555 0101")
    refute same?("555-0101", "212-555-0101")
    refute same?("+1 212 555 0101", "555-0101")
    refute same?("", "")
    refute same?("555-0101", "555-0102")
  end
end
