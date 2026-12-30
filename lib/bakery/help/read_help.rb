# frozen_string_literal: true

require "json"

module Bakery
  # The help of the app, as help/make.rb made it for a device. It takes no bakery, since somebody
  # can need it before there is one, and when theirs can't be opened.
  class ReadHelp
    # A page by its path in the help, with what is said in its headings and in the rest of it.
    Page = Data.define(:path, :title, :summary, :headings, :text)

    # What the maker lists the pages in, and the page that leads to all others.
    PAGES = "pages.json"
    CONTENTS = "index.html"

    # What somebody types around the words that say what they look for.
    AROUND = %w[a about an and are at be can do does for from how i in is it me my of on or the to we what when where why with].freeze
    # What the end of a word adds to it, as in "cancelled", "orders", and "berries".
    ENDING = /(?<=...)(?:ings?|ied|ies|ed|es|e|s|y)\z/

    attr_reader :folder

    # `folder` is where the help of the device is. An app without one lacks it.
    def initialize(folder)
      @folder = folder
      @searched = {} #: Hash[String, Hash[Integer, Array[String]]]
    end

    def there? = pages.any?

    # Every page but the one that leads to them.
    def all = pages.reject { |page| page.path == CONTENTS }

    # The page that is made of one of the suite's, such as how-to/count-a-shelf.md, or nil.
    def page(source) = pages.find { |page| page.path == source.sub(/\.md\z/, ".html") }

    # The pages that have all of the words, in some form, with those first that are about them. The
    # last word can be half typed.
    def look_up(words)
      forms = (ReadHelp.words(words) - AROUND).map { |word| ReadHelp.form(word) }
      return [] if forms.empty?

      found = all.reject { |page| forms.any? { |form| weight(page, form).zero? } }
      found.sort_by.with_index { |page, at| [-forms.sum { |form| weight(page, form) }, at] }
    end

    # The words of a text as somebody types them, without capitals, accents, and apostrophes.
    def self.words(text) = text.unicode_normalize(:nfd).gsub(/[\p{Mn}'’]/, "").downcase.split(/[^[:alnum:]]+/).reject(&:empty?)

    # What each form of a word matches, by its beginning, such as "shelf" and "shelves".
    def self.form(word)
      stem = word.sub(ENDING, "")
      stem = stem.sub(/([^aeiou])\1\z/, '\1') unless stem == word
      /\A#{stem.sub(/[fv]\z/, '[fv]')}/
    end

    private

    def pages = @pages ||= File.file?(list) ? JSON.parse(File.read(list, encoding: "UTF-8")).map { |page| Page.new(**page) } : []
    def list = File.join(folder, PAGES)

    def weight(page, form) = searched(page).find { |_, words| words.grep(form).any? }&.first || 0

    # What counts most first, each with its words.
    def searched(page) = @searched[page.path] ||= { 9 => page.title, 3 => page.headings, 1 => page.text }.transform_values { |text| ReadHelp.words(text) }
  end
end
