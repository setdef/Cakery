# frozen_string_literal: true

# What somebody finds in the help, on every device. It opens nothing.
require "json"
require "minitest/autorun"
require "tmpdir"
require_relative "held_to_signatures"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)

class ReadHelpTest < Minitest::Test
  PAGES = [
    { "path" => "index.html", "title" => "Cakery Help", "summary" => "", "headings" => "", "text" => "Cancel an order. Count a shelf." },
    { "path" => "how-to/cancel.html", "title" => "Cancel an order that is paid", "summary" => "They get their money back.", "headings" => "The fee", "text" => "The customer gets their money back, less a fee." },
    { "path" => "how-to/count.html", "title" => "Count a shelf", "summary" => "", "headings" => "What was lost", "text" => "Take off what was spilled. Berries and flour, by the bag. It can’t be undone after the order is paid." },
    { "path" => "reference/crème.html", "title" => "Crème brûlée", "summary" => "", "headings" => "", "text" => "Baked for 40 minutes at 325." }
  ].freeze

  def help(pages = PAGES)
    Dir.mktmpdir do |folder|
      File.write(File.join(folder, "pages.json"), JSON.generate(pages)) if pages
      yield Bakery::ReadHelp.new(folder)
    end
  end

  def found(words) = help { |help| help.look_up(words).map { |page| page.path[%r{(\w+)\.html}, 1] || page.path } }

  def test_a_page_is_found_by_the_words_that_a_baker_types
    { "count" => %w[count], "money back" => %w[cancel], "cancelled orders" => %w[cancel], "How do I cancel an order?" => %w[cancel], "SPILLING" => %w[count], "berry" => %w[count], "can't undo" => %w[count], "flo" => %w[count], "shelves" => %w[count] }.each { |words, paths| assert_equal paths, found(words), words }
    assert_equal ["Crème brûlée"], (help { |help| help.look_up("creme brulee").map(&:title) })
    assert_equal ["Crème brûlée"], (help { |help| help.look_up("baking 325").map(&:title) })
  end

  # Somebody who types a title gets that page before those that only speak of it.
  def test_the_page_that_is_about_the_words_comes_first
    assert_equal %w[cancel count], found("paid order")
    assert_equal %w[count], found("lost")
  end

  def test_nothing_is_found_by_other_words_or_by_none
    ["dragon", "count dragon", "", "  ", "how do I", "?"].each { |words| assert_empty found(words), words }
  end

  # The contents lead to every page, and would come with each of them.
  def test_the_contents_are_no_result = refute_includes(help { |help| help.look_up("cancel").map(&:path) }, "index.html")

  def test_there_is_a_help_only_where_one_was_made
    assert(help(&:there?))
    refute(help(nil, &:there?))
    assert_empty(help(nil) { |help| help.look_up("shelf") })
  end

  def test_a_page_has_its_place_where_the_help_has_it
    help do |help|
      assert_equal "how-to/count.html", help.page("how-to/count.md")&.path
      assert_nil help.page("how-to/lost.md")
    end
    assert_nil(help(nil) { |help| help.page("how-to/count.md") })
  end

  # A page that a screen leads to, and one that nobody has written yet.
  def test_a_screen_leads_to_the_page_about_it_or_to_the_contents
    copies = PAGES[2].merge("path" => Bakery::SeeHelp::ABOUT[:copies].sub(".md", ".html"))
    help([PAGES[0], copies]) do |read|
      controller, help = Bakery::Around.help(read)
      asked = ->(topic) { controller.look_at(topic).then { help.page } }

      assert_equal ["Count a shelf", "Cakery Help", "Cakery Help"], [:copies, :cant_open, nil].map { |topic| asked.call(topic).title }
      controller.find(copies["path"])

      assert_equal "Count a shelf", help.page&.title
      controller.find("how-to/gone.html")

      assert_nil help.page
      controller.look_up("spilled")

      assert_equal [["Count a shelf"], nil], [help.pages.map(&:title), help.nothing]
      controller.look_up(" dragon")

      assert_equal "Nothing About “dragon”", help.nothing.title
    end
  end
end
