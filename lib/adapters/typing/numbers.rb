# frozen_string_literal: true

require_relative "typed"

module Bakery
  # The numbers that somebody types into the fields of a form. It remembers a text that isn't
  # one, so that nobody writes down less than what they typed.
  class Numbers
    def initialize = @wrong = {}

    # The number in the text of a field, or nil. `field` is any name for it, and `unit` what the
    # number counts.
    def read(field, text, unit = nil) = read_all(field, [[text, unit]]).first

    # The numbers of fields that come and go together, such as the lines of a recipe, from the
    # text and the unit of each.
    def read_all(field, texts)
      numbers = texts.map { |text, unit| Typed.number(text, unit) }
      wrong = texts.zip(numbers).find { |(text, _unit), number| number.nil? && !text.strip.empty? }
      wrong ? @wrong[field] = wrong.first.first.strip : @wrong.delete(field)
      numbers
    end

    # What a field shows: the text that isn't a number, or else its number.
    def shown(field, number) = @wrong[field] || Typed.write(number)

    # The text of a field that isn't a number, or nil.
    def unread(field) = @wrong[field]

    # What to say while some text isn't a number, or nil.
    def trouble = @wrong.each_value.first&.then { |text| "“#{text}” isn’t a number." }
  end
end
