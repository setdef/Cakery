# frozen_string_literal: true

require "markly"
require "pathname"
require_relative "device"
require_relative "headings"
require_relative "writer"

module BakeryHelp
  # A page of the suite, as the reader of one device gets it: what is for other devices alone is
  # gone, and nothing says any more which device something is for.
  class Page
    # Which way a link or a picture leads: to a `path` in the suite, or nil for one that leads
    # elsewhere, and to the `anchor` of a heading there, or nil.
    Reference = Data.define(:node, :path, :anchor)

    # As GitHub reads it.
    EXTENSIONS = %i[table strikethrough autolink].freeze
    # The contents, which GitHub shows for the folder.
    CONTENTS = "README.md"

    attr_reader :path, :references, :pictures, :faults

    # `path` is that in the suite, such as how-to/take-an-order.md.
    def initialize(path, text, device)
      @path = path
      @device = device
      @faults = []
      # GitHub shows straight quotes, and the system writes curved ones, so the apps do.
      @root = Markly.parse(text.dup.force_encoding(Encoding::UTF_8), flags: Markly::SMART, extensions: EXTENSIONS)
      @headings = Headings.new(@root)
      check_form
      choose_sections
      choose(@root)
      drop_empty_sections
      check_what_is_left
      @references, @pictures = %i[link image].map { |type| all(type).map { |node| reference(node) } }
    end

    # Whether there is something for the device.
    def there? = !title.nil?
    def title = all(:header).first&.then { |node| Page.plain(node) }
    # What a search shows under the title.
    def summary = all(:paragraph).first&.then { |node| Page.plain(node).gsub(/\s+/, " ") }.to_s

    # What a search looks through beside the title: the other headings, and the rest of the text, in
    # which what is apart on the page is apart too.
    def headings = all(:header).drop(1).map { |node| Page.plain(node) }.join("\n")
    def text = [*all(:paragraph), *all(:code_block), *all(:table_cell)].map { |node| Page.words(node) }.reject(&:empty?).join("\n")

    # The headings that a link can lead to.
    def anchors = all(:header).map { |node| @headings.anchor(node) }

    # The page as HTML, with links to the other pages as HTML, and without what every page has around it.
    def html
      @references.each { |link| link.node.url = Page.made(link.node.url) if link.path }
      Writer.new(@headings, extensions: EXTENSIONS).render(@root)
    end

    # What is wrong at a node, in words for whoever writes the suite.
    def at(node, words) = "docs/#{path}:#{node.source_position[:start_line]}: #{words}"

    # The file that is made of one of the suite's, or a link to it.
    def self.made(path) = path.sub(/README\.md(?=#|\z)/, "index.html").sub(/\.md(?=#|\z)/, ".html")
    def self.plain(node) = node.to_plaintext.strip
    # The same on one line. The parser would draw a cell of a table with its border.
    def self.words(node)
      parts = []
      node.walk { |part| parts << (%i[text code code_block].include?(part.type) ? part.string_content : (" " if %i[softbreak linebreak].include?(part.type))) }
      parts.join.gsub(/\s+/, " ").strip
    end

    private

    def fault(node, words) = @faults << at(node, words)
    def all(type) = [].tap { |found| @root.walk { |node| found << node if node.type == type } }
    def children(node) = node.enum_for(:each).to_a

    def check_form
      first, *others = all(:header).select { |node| node.header_level == 1 }
      @faults << "docs/#{path}:1: a page begins with its title, as `# Take an order`" unless first && @root.first_child == first
      others.each { |node| fault(node, "a page has one title, and `##` for what is below it") }
    end

    # What a heading for other devices is about goes with it.
    def choose_sections
      children(@root).select { |node| node.type == :header }.each do |heading|
        words = Page.plain(heading)
        fault(heading, "a heading says what it is about, and at its end for which device, as `## Print the plan on a Mac`") if words.match?(Device::ALMOST)
        devices = Device.ending(words) or next
        devices.include?(@device) ? cut(heading.last_child, Device::ENDING) : section(heading).each(&:delete)
      end
    end

    # A heading and all until the next one of its level or above.
    def section(heading)
      below = [heading]
      node = heading
      below << node while (node = node.next) && !(node.type == :header && node.header_level <= heading.header_level)
      below
    end

    # Keeps what is for the device in a block, however deep.
    def choose(block)
      parts = children(block)
      choose_part(parts.shift, parts) while parts.any?
    end

    # `rest` is what comes after the part, of which this takes what is folded up with it.
    def choose_part(part, rest)
      return choose_folded(part, rest) if part.type == :html && part.string_content.match?(OPENING)

      devices = device_after_link(part)
      return part.delete if devices && !devices.include?(@device)

      cut(part.first_child.last_child, Device::ENDING) if devices
      return unless %i[list list_item blockquote].include?(part.type)

      choose(part)
      part.delete if part.first_child.nil?
    end

    # GitHub folds up what is between two lines of HTML, under the words for whom it is. The reader on
    # the device gets the steps alone.
    OPENING = /\A<details>/
    FOLDED = %r{\A<details>\n\s*<summary>(.*)</summary>\n?\z}
    CLOSING = %r{\A</details>\n?\z}
    private_constant :OPENING, :FOLDED, :CLOSING

    def choose_folded(opening, rest)
      devices = opening.string_content[FOLDED, 1]&.then { |words| Device.labeled(words) }
      return fault(opening, "steps for a device are folded up under it, as `<details>`, and on the next line `<summary>On a Mac</summary>` or `<summary>On an iPhone or iPad</summary>`") unless devices

      inside = rest.take_while { |part| !closing?(part) }
      return fault(opening, "`</details>` is missing below, with an empty line before and after it") if inside.size == rest.size

      rest.shift(inside.size)
      [opening, rest.shift].each(&:delete)
      devices.include?(@device) ? choose_inside(inside) : inside.each(&:delete)
    end

    def closing?(part) = part.type == :html && part.string_content.match?(CLOSING)
    def choose_inside(parts) = (choose_part(parts.shift, parts) while parts.any?)

    # For which devices the contents have a link, as `- [Keys](reference/keys.md) on a Mac or iPad`.
    def device_after_link(part)
      words = part.first_child if path == CONTENTS && part.type == :list_item && part.first_child&.type == :paragraph
      Device.ending(Page.plain(words)) if words && words.first_child.type == :link && words.last_child.type == :text
    end

    def cut(text, pattern) = text.string_content = text.string_content.sub(pattern, "")

    # Of a section whose steps were for other devices, the heading has nothing more to say.
    def drop_empty_sections
      children(@root).select { |node| node.type == :header }.reverse_each { |heading| heading.delete if section(heading).size == 1 }
    end

    def check_what_is_left
      (all(:html) + all(:inline_html)).each { |node| fault(node, "HTML isn’t in the app. Say it in Markdown") unless node.string_content.match?(OPENING) }
      all(:strong).each { |node| fault(node, "“#{Page.plain(node)}” doesn’t say here for which device something is. Fold up what is for it, under `<summary>On a Mac</summary>`") if Page.plain(node).match?(Device::ALMOST) }
      all(:blockquote).each { |node| fault(node, "the app doesn’t know GitHub’s alerts. Write `> **Warning:**`") if Page.plain(node).start_with?("[!") }
      all(:image).each { |node| fault(node, "the picture has no words for whoever can’t see it, as `![An order, with its cake](…)`") if Page.plain(node).empty? }
    end

    def reference(node)
      return Reference.new(node, nil, nil) if node.url.match?(%r{\A(?:https?://|mailto:)})

      place, anchor = node.url.split("#", 2)
      Reference.new(node, place.to_s.empty? ? path : (Pathname(path).dirname + place).cleanpath.to_s, anchor)
    end
  end
end
