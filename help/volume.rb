# frozen_string_literal: true

require_relative "page"

module BakeryHelp
  # The help for one device: its contents and the pages that they lead to, and what is wrong with it.
  class Volume
    CONTENTS = Page::CONTENTS
    # The kinds of page that Diátaxis tells apart, each in a folder.
    KINDS = %w[tutorials how-to reference explanation].freeze

    # The pages by their paths, the contents among them.
    attr_reader :device, :pages

    # `files` has what is in each file of the suite, by its path there.
    def initialize(files, device)
      @files = files
      @device = device
      @pages = files.select { |path, _| path.end_with?(".md") }.map { |path, text| Page.new(path, text, device) }.select(&:there?).to_h { |page| [page.path, page] }
    end

    # Contents without a page to go to are no help.
    def empty? = (pages.keys - [CONTENTS]).empty?
    # What the contents call it, such as "Cakery Help".
    def title = pages.fetch(CONTENTS).title
    # The paths of the pictures that show.
    def pictures = pages.values.flat_map { |page| page.pictures.map(&:path) }.uniq & @files.keys

    def faults
      return [] if empty?
      return ["docs/#{CONTENTS}: there are no contents #{device.in_words}"] unless pages.key?(CONTENTS)

      [*pages.values.flat_map { |page| [*page.faults, *lost_links(page), *lost_pictures(page)] }, *out_of_place, *forgotten]
    end

    private

    def lost_links(page)
      page.references.select(&:path).filter_map do |link|
        found = pages[link.path]
        next page.at(link.node, "the link to #{link.path} leads nowhere #{device.in_words}") unless found

        page.at(link.node, "#{link.path} has no heading ##{link.anchor} #{device.in_words}") unless link.anchor.nil? || found.anchors.include?(link.anchor)
      end
    end

    def lost_pictures(page) = page.pictures.reject { |picture| @files.key?(picture.path) }.map { |picture| page.at(picture.node, "there is no picture #{picture.path || picture.node.url} in the suite") }

    def out_of_place = pages.keys.reject { |path| path == CONTENTS || path.match?(%r{\A(?:#{KINDS.join('|')})/[^/]+\z}) }.map { |path| "docs/#{path}: a page is in one of the folders #{KINDS.join(', ')}" }

    # Nobody finds a page that the contents don't lead to.
    def forgotten = (pages.keys - [CONTENTS, *pages.fetch(CONTENTS).references.map(&:path)]).map { |path| "docs/#{path}: docs/#{CONTENTS} has no link to it #{device.in_words}" }
  end
end
