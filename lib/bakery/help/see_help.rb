# frozen_string_literal: true

require_relative "output"
require_relative "read_help"

module Bakery
  # Somebody looks something up in the help.
  class SeeHelp
    # What somebody meets rarely and with a worry, each with the page of the suite that is about it.
    # help_test.rb fails when the suite lacks one of them.
    ABOUT = {
      cant_open: "how-to/open-a-bakery-that-cant-open.md", copies: "how-to/copy-the-bakery-and-bring-it-back.md",
      sharing: "how-to/share-the-bakery-with-your-devices.md", people: "how-to/work-with-others-in-one-bakery.md"
    }.freeze

    # `read` is a ReadHelp, and `output` answers _HelpOutput.
    def initialize(read, output)
      @read = read
      @output = output
    end

    # Whether anybody has written any, and where the pages are.
    def look = @output.help(there: @read.there?, folder: @read.folder)

    # Each of these tells `output` a page. This is the one about one of ABOUT, or with nil, the contents, which also stand in for a page
    # that isn't there. The help has to be there.
    def look_at(topic) = page(@read.page(ABOUT.fetch(topic, ReadHelp::CONTENTS)) || contents)
    # The one at a path that somebody has from elsewhere, such as the system's search. One that this version of the app has no
    # more leads to the contents.
    def open(path) = page(@read.page(path) || contents)
    # The one at a path, or that there is none, also by the name that it has in the suite.
    def look_for(path) = @read.page(path).then { |found| found ? page(found) : @output.gone }

    # The pages that somebody looks for by these words, the likeliest first.
    def look_up(words) = @output.found(@read.look_up(words).map { |one| told(one) }, words)

    private

    def contents = @read.page(ReadHelp::CONTENTS) || raise(ArgumentError, "there is no help")
    def page(found) = @output.page(told(found))
    def told(page) = Output::HelpPage.new(page.path, page.title, page.summary)
  end
end
