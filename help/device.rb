# frozen_string_literal: true

module BakeryHelp
  # A device that has the bakery's app, whose reader gets the steps for it alone. The suite says
  # which devices something is for in the words that GitHub shows of what is folded up: "On a Mac",
  # "On an iPhone or iPad".
  Device = Data.define(:name)

  class Device
    MAC, IPHONE, IPAD = ALL = %w[Mac iPhone iPad].map { |name| new(name) }.freeze

    NAME = Regexp.union(ALL.map(&:name))
    NAMES = /an? #{NAME}(?:(?:, #{NAME})*,? or (?:an? )?#{NAME})?/
    # What stands over steps that are folded up.
    LABEL = /\AOn #{NAMES}\z/
    # What a heading ends with, and in the contents what comes after a link.
    ENDING = / on #{NAMES}\z/
    # Whoever writes one of these meant a label.
    ALMOST = /\A(?:(?:on|in|for) )?(?:(?:an?|the|your) )?#{NAME}(?:(?:,| or| and|,? or an?|,? and an?) ?#{NAME})*:?\z/i

    # Such as "on a Mac", and its word in the name of a folder.
    def in_words = "on #{self == MAC ? 'a' : 'an'} #{name}"
    def folder = name.downcase

    def self.in(words) = ALL.select { |device| words.match?(/\b#{device.name}\b/) }
    def self.labeled(text) = (self.in(text) if text.match?(LABEL))
    def self.ending(text) = (self.in(text[ENDING]) if text.match?(ENDING))
  end
end
