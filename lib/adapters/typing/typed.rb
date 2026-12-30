# frozen_string_literal: true

require_relative "measure"

module Bakery
  # Numbers as people write them: 2, 1.5, 1 1/2, $40, or 1,500, and with a unit, such as 8 oz.
  # It is the same in every country, since the bakery writes its amounts in one way.
  module Typed
    PLAIN = /\A\d*\.?\d+\z|\A\d+\.\z/
    FRACTION = %r{\A(?:(\d+)[\s-]+)?(\d+)\s*/\s*([1-9]\d*)\z}
    VULGAR = { "¼" => "1/4", "½" => "1/2", "¾" => "3/4", "⅓" => "1/3", "⅔" => "2/3", "⅛" => "1/8" }.freeze

    # The number in a text, or nil when there is none. `unit` is what it counts: a text with
    # another unit for the same thing, such as ounces where it counts pounds, gives as many of that.
    def self.number(text, unit = nil)
      amount, other = parts(text)
      factor = other ? Measure.factor(other, unit.to_s) : 1
      number = factor && count(amount)&.*(factor)
      number && tidy(factor == 1 ? number : number.round(3))
    end

    # The unit that somebody wrote after the number, or nothing.
    def self.unit(text) = parts(text).last.to_s

    # A number as a field to type in has it.
    def self.write(number) = number.nil? ? "" : tidy(number.round(3)).to_s

    def self.parts(text)
      plain = text.gsub(/[#{VULGAR.keys.join}]/) { |one| " #{VULGAR.fetch(one)}" }.delete("$").strip
      amount, unit, = plain.partition(/(?<=[\d\s])\p{L}.*\z/m)
      [amount.strip, (unit unless unit.empty?)]
    end

    # A comma stands between thousands where three digits follow it, and else before a fraction.
    def self.count(text)
      whole, part, of = text.match(FRACTION)&.captures
      return (whole.to_i + Rational(part.to_i, of.to_i)).to_f if part

      plain = text.match?(/\A\d{1,3}(,\d{3})+(\.\d+)?\z/) ? text.delete(",") : text.tr(",", ".")
      plain.to_f if plain.match?(PLAIN)
    end

    def self.tidy(number) = (number % 1).zero? ? number.to_i : number
    private_class_method :parts, :count, :tidy
  end
end
