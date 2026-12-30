# frozen_string_literal: true

# Makes the help that the app shows of the Markdown in docs/, for each device:
#
#     bundle exec rake help
#
# DESIGN.md says how to write it. Without a page there, the app has no help.
require_relative "suite"

suite = BakeryHelp::Suite.read
faults = suite.faults
abort [*faults, "Nothing was made."].join("\n") if faults.any?

changed = suite.out_of_date
suite.write
puts changed.empty? ? "The help is as it was." : "Made #{changed.size} files."
