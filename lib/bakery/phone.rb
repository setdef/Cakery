# frozen_string_literal: true

module Bakery
  # Phone numbers as people write them.
  module Phone
    # A number with its country code, and the digits of it.
    Number = Data.define(:digits, :international)

    # Whether two are one number: by their digits, and also when one lacks the country code that
    # the other has. A zero that begins a number at home stands in its place.
    def self.same?(one, other)
      first = read(one)
      second = read(other)
      return false if first.digits.empty? || second.digits.empty?
      return code_apart?(first, second) if first.international && !second.international
      return code_apart?(second, first) if second.international && !first.international

      first.international ? first.digits == second.digits : one_apart?(first.digits, second.digits)
    end

    def self.read(text)
      digits = text.delete("^0-9")
      return Number.new(digits.delete_prefix("00"), true) if digits.start_with?("00")

      Number.new(digits, text.strip.start_with?("+"))
    end

    # A country code has one to three digits, and none where somebody left out its plus.
    def self.code_apart?(with, without)
      home = without.digits.sub(/\A0+/, "")
      with.digits.end_with?(home) && (with.digits.size - home.size).between?(0, 3)
    end

    # At home in North America, a number can begin with 1.
    def self.one_apart?(one, other) = one == other || (one.size == 10 && other == "1#{one}") || (other.size == 10 && one == "1#{other}")
    private_class_method :read, :code_apart?, :one_apart?
  end
end
