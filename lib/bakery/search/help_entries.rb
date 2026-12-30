# frozen_string_literal: true

require_relative "../help/read_help"
require_relative "search_entries"

module Bakery
  # What of the help the system's search finds: each page that the device has. They belong to no bakery,
  # and are there before somebody has one.
  class HelpEntries
    # Below whatever the bakery has of the same words.
    RANK = 0.0

    # `help` is a ReadHelp, and `words` is as SearchEntries has it, with `page` for a page.
    def initialize(help, words)
      @help = help
      @words = words
    end

    def there? = @help.there?
    def candidates = { "page" => @help.all.map(&:path) }
    def entered?(kind, path) = !of(kind, path).nil?

    # The Entry of a page, or nil. A baker finds it by what its title and its headings say, and tells it
    # from an order by the word before what it is about.
    def of(kind, path)
      page = @help.all.find { |one| one.path == path } if kind == "page"
      return unless page

      title, text = @words.page(page.title, page.summary)
      SearchEntries::Entry.new("page", path, title, text, [page.title, *page.headings.lines(chomp: true)].reject(&:empty?), nil, RANK)
    end
  end
end
