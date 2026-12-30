# frozen_string_literal: true

require "json"
require_relative "journal"

module Bakery
  # What somebody has of a bakery that isn't theirs, beside its journal: the `zone` that it has
  # in iCloud, the id of the `owner` of that, the id of the person at this device (`me`), what
  # the bakery is called there, and whether this person may change it or only look.
  Membership = Data.define(:zone, :owner, :me, :name, :may_change)

  class Membership
    FILE = "Membership.json"
    # What it is called until its name is here, which an invitation needn't have.
    UNNAMED = "Another Bakery"

    # The one in a folder, or nil in the folder of a bakery that belongs to whoever has the device.
    def self.in(path)
      file = File.join(path, FILE)
      return unless File.exist?(file)

      parts = JSON.parse(File.read(file, encoding: "UTF-8"), symbolize_names: true).slice(*members) #: untyped
      new(**parts)
    end

    def called = name.empty? ? UNNAMED : name

    # Keeps it in a folder. It goes there before the journal does.
    def keep_in(path) = Journal.write_file(File.join(path, FILE), [JSON.generate(to_h)])
  end
end
