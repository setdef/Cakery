# frozen_string_literal: true

# The help that both apps show, and how it is made of the Markdown in docs/. It opens nothing.
require "json"
require "minitest/autorun"
require "tmpdir"
require_relative "../help/suite"
require_relative "../lib/bakery/help/see_help"

class HelpTest < Minitest::Test
  Suite = BakeryHelp::Suite

  def test_nothing_is_wrong_with_the_suite = assert_empty(Suite.read.faults)

  def test_the_apps_show_what_is_in_the_suite_now
    assert_empty Suite.read.out_of_date, "Make the help again: bundle exec rake help"
  end

  # A screen of either app leads to each of these. Until there is a page, the apps offer no help.
  def test_the_suite_has_the_pages_that_the_screens_lead_to = assert_empty(lacking(Suite.read))

  def test_whoever_leaves_out_a_page_that_a_screen_leads_to_is_told
    assert_equal Bakery::SeeHelp::ABOUT.values.product(%w[mac iphone ipad]).map { |page, folder| "#{page} in #{folder}" }, lacking(suite)
    assert_empty lacking(Suite.new({}))
  end

  def lacking(suite)
    lists = suite.made.select { |path, _| path.end_with?("pages.json") }.to_h { |path, text| [File.dirname(path), JSON.parse(text).map { |page| page["path"] }] }
    Bakery::SeeHelp::ABOUT.values.product(lists.keys).reject { |page, folder| lists[folder].include?(BakeryHelp::Page.made(page)) }.map { |page, folder| "#{page} in #{folder}" }
  end

  # A suite with a page of each kind, one of which is for a Mac alone.
  WRITTEN = {
    "README.md" => <<~MD,
      # Cakery Help

      - [Your first order](tutorials/first-order.md)
      - [Count a shelf](how-to/count-a-shelf.md)
      - [Print the plan](how-to/print-the-plan.md) on a Mac
    MD
    "tutorials/first-order.md" => <<~MD,
      # Your first order

      We take an order & hand it over.

      1. Begin it:

         <details>
         <summary>On a Mac</summary>

         Choose **File > New Order**.

         </details>

         <details>
         <summary>On an iPhone or iPad</summary>

         Tap the plus sign.

         </details>

      2. <details>
         <summary>On an iPad</summary>

         Turn it.

         </details>
      3. See [the shelf](../how-to/count-a-shelf.md#whats-next).

      ![The order](../pictures/order.png)
    MD
    "how-to/count-a-shelf.md" => "# Count a shelf\n\nType what is there.\n\n## Use the keys on a Mac\n\nPress Return.\n\n### Twice\n\nAnd again.\n\n## Turn it\n\n<details>\n<summary>On an iPad</summary>\n\nSideways.\n\n</details>\n\n## What’s next?\n\nBake.\n",
    "how-to/print-the-plan.md" => "# Print the plan on a Mac\n\nChoose **File > Print**.\n",
    "pictures/order.png" => "\x89PNG".b
  }.freeze

  def suite(changes = {}) = Suite.new(WRITTEN.merge(changes).compact)
  def page(path, **) = suite(**).made.fetch(path)[/<main>\n(.*)\n<\/main>/m, 1].force_encoding("UTF-8")

  def test_a_suite_that_is_in_order_has_no_faults = assert_empty(suite.faults)

  def test_each_device_gets_the_steps_for_it_alone
    mac, iphone, ipad = %w[mac iphone ipad].map { |folder| page("#{folder}/tutorials/first-order.html") }

    assert_equal [2, 2, 3], [mac, iphone, ipad].map { |text| text.scan("<li>").size }
    assert_includes mac, "<li>\n<p>Begin it:</p>\n<p>Choose <strong>File &gt; New Order</strong>.</p>\n</li>"
    [iphone, ipad].each { |text| assert_includes text, "<p>Tap the plus sign.</p>" }
    assert_includes ipad, "<p>Turn it.</p>"
    [mac, iphone, ipad].each { |text| refute_match(/On an? /, text) }
  end

  def test_a_heading_goes_with_what_is_under_it
    headings = ->(folder) { page("#{folder}/how-to/count-a-shelf.html").scan(/<h\d id="(.*?)">(.*?)</) }

    assert_equal [["count-a-shelf", "Count a shelf"], ["use-the-keys-on-a-mac", "Use the keys"], %w[twice Twice], ["whats-next", "What’s next?"]], headings.call("mac")
    assert_equal [["count-a-shelf", "Count a shelf"], ["whats-next", "What’s next?"]], headings.call("iphone")
    assert_equal ["Count a shelf", "Turn it", "What’s next?"], headings.call("ipad").map(&:last)
  end

  # The search of an app looks through these, and has nothing of what is for another device.
  def test_each_device_has_a_list_of_its_pages
    mac, ipad = %w[mac ipad].map { |folder| JSON.parse(suite.made.fetch("#{folder}/pages.json")).to_h { |page| [page["path"], page] } }

    assert_equal %w[index.html how-to/count-a-shelf.html how-to/print-the-plan.html tutorials/first-order.html].sort, mac.keys.sort
    assert_equal({ "path" => "how-to/count-a-shelf.html", "title" => "Count a shelf", "summary" => "Type what is there.", "headings" => "Turn it\nWhat’s next?", "text" => "Type what is there.\nSideways.\nBake." }, ipad["how-to/count-a-shelf.html"])
    assert_includes mac["tutorials/first-order.html"]["text"], "Choose File > New Order."
    refute_includes ipad["tutorials/first-order.html"]["text"], "New Order"
  end

  def test_a_table_is_searched_cell_by_cell
    listed = suite("how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n| Stage | Next |\n| - | - |\n| Ready | Hand *Over* |\n").made.fetch("mac/pages.json")

    assert_equal %w[Stage Next Ready] + ["Hand Over"], JSON.parse(listed).find { |page| page["title"] == "Print the plan" }["text"].split("\n")
  end

  # In the largest text, each row of a table stands by itself, away from the headings of the columns.
  def test_a_cell_has_the_heading_of_its_column_where_a_row_has_several
    text = "# Print the plan on a Mac\n\n| Stage | What is so | Next |\n| - | - | - |\n| Ready | It “waits” | Hand Over |\n\n| Key | Does |\n| - | - |\n| P | Prints |\n"
    page = suite("how-to/print-the-plan.md" => text).made.fetch("mac/how-to/print-the-plan.html").dup.force_encoding("UTF-8")

    assert_includes page, "<td>Ready</td>\n<td data-head=\"What is so\">It “waits”</td>\n<td data-head=\"Next\">Hand Over</td>"
    assert_includes page, "<td>P</td>\n<td>Prints</td>"
  end

  def test_a_page_for_a_mac_alone_is_in_no_other_help
    printing = suite.made.keys.grep(/print/)

    assert_equal ["mac/how-to/print-the-plan.html"], printing
    refute_includes page("iphone/index.html"), "Print"
    assert_includes page("mac/index.html"), '<a href="how-to/print-the-plan.html">Print the plan</a>'
  end

  def test_a_link_leads_from_page_to_page_as_it_does_on_github
    assert_includes page("ipad/tutorials/first-order.html"), '<a href="../how-to/count-a-shelf.html#whats-next">'
    assert_includes page("ipad/how-to/count-a-shelf.html", "how-to/count-a-shelf.md" => "# Count a shelf\n\n[All](../README.md)\n\n## What’s next?\n\n[A shop](https://example.com/a.md)\n"), '<a href="../index.html">All</a>'
    assert_equal %w[a b-c- 2 2-1], page("ipad/how-to/count-a-shelf.html", "how-to/count-a-shelf.md" => "# A\n\n## B, c?-\n\nOne.\n\n## 2.\n\nTwo.\n\n## 2\n\nBake.\n").scan(/id="(.*?)"/).flatten
  end

  # Whoever writes a page types straight marks, as in any Markdown.
  def test_quotes_look_as_the_system_writes_them
    changed = { "how-to/count-a-shelf.md" => "# Count a shelf\n\nChoose \"It's Out\", and type `6'`.\n\n## What's next?\n\nBake.\n" }

    assert_includes page("ipad/how-to/count-a-shelf.html", **changed), "Choose “It’s Out”, and type <code>6'</code>."
    assert_empty suite(changed).faults
  end

  def test_whoever_searches_or_listens_has_the_words_for_it
    text = suite.made.fetch("iphone/tutorials/first-order.html")

    assert_includes text, "<title>Your first order</title>\n<meta name=\"description\" content=\"We take an order &amp; hand it over.\">"
    assert_includes text, '<html lang="en">'
    assert_includes text, '<img src="../pictures/order.png" alt="The order" />'
  end

  # What somebody gets wrong in a hurry, and what they are told.
  WRONG = {
    { "how-to/print-the-plan.md" => "# Print the plan\n\nChoose **File > Print**.\n" } => ["docs/how-to/print-the-plan.md: docs/README.md has no link to it on an iPhone", "docs/how-to/print-the-plan.md: docs/README.md has no link to it on an iPad"],
    { "README.md" => "# Cakery Help\n\n- [Your first order](tutorials/first-order.md)\n- [Print the plan](how-to/print-the-plan.md)\n- [Count a shelf](how-to/count-a-shelf.md)\n" } => ["docs/README.md:4: the link to how-to/print-the-plan.md leads nowhere on an iPhone", "docs/README.md:4: the link to how-to/print-the-plan.md leads nowhere on an iPad"],
    { "README.md" => nil } => ["docs/README.md: there are no contents on a Mac", "docs/README.md: there are no contents on an iPhone", "docs/README.md: there are no contents on an iPad"],
    { "how-to/count-a-shelf.md" => "# Count a shelf\n\n[Keys](#use-the-keys)\n\n## What’s next?\n\nBake.\n" } => BakeryHelp::Device::ALL.map { |device| "docs/how-to/count-a-shelf.md:3: how-to/count-a-shelf.md has no heading #use-the-keys #{device.in_words}" },
    { "how-to/count-a-shelf.md" => "# Count a shelf\n\n[All](../../README.md)\n\n## What’s next?\n\nBake.\n" } => BakeryHelp::Device::ALL.map { |device| "docs/how-to/count-a-shelf.md:3: the link to ../README.md leads nowhere #{device.in_words}" },
    { "pictures/order.png" => nil } => ["docs/tutorials/first-order.md:29: there is no picture pictures/order.png in the suite"],
    { "pictures/old.png" => "" } => ["docs/pictures/old.png: no page shows it"],
    { "oven.md" => "# The oven\n\nHot.\n" } => ["docs/oven.md: a page is in one of the folders tutorials, how-to, reference, explanation", *BakeryHelp::Device::ALL.map { |device| "docs/oven.md: docs/README.md has no link to it #{device.in_words}" }],
    { "how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n![](../pictures/order.png)\n" } => ["docs/how-to/print-the-plan.md:3: the picture has no words for whoever can’t see it, as `![An order, with its cake](…)`"],
    { "how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n<b>Now</b>\n" } => ["docs/how-to/print-the-plan.md:3: HTML isn’t in the app. Say it in Markdown"],
    { "how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n> [!NOTE]\n> Now\n" } => ["docs/how-to/print-the-plan.md:3: the app doesn’t know GitHub’s alerts. Write `> **Warning:**`"],
    { "how-to/count-a-shelf.md" => "# Count a shelf\n\n## What’s next?\n\nBake.\n\n# Again\n\nNow.\n" } => ["docs/how-to/count-a-shelf.md:7: a page has one title, and `##` for what is below it"],
    { "how-to/print-the-plan.md" => "# Print the plan on a Mac\n\nNow.\n\n## On a Mac\n\nNow.\n" } => ["docs/how-to/print-the-plan.md:5: a heading says what it is about, and at its end for which device, as `## Print the plan on a Mac`"]
  }.freeze

  def test_whoever_gets_something_wrong_is_told_what_and_where
    WRONG.each { |changes, told| assert_equal told.sort, suite(changes).faults.sort, changes.inspect }
    ["**On a Mac:** Click.", "- **On a Mac:** Click.", "**Mac:** Click.", "**On an iPhone and iPad:** Tap.", "| a |\n| - |\n| **On a Mac:** b |"].each do |text|
      faults = suite("how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n#{text}\n").faults

      assert_match(/\Adocs\/how-to\/print-the-plan\.md:\d: “.*” doesn’t say here for which device/, faults.first.to_s, text)
    end
  end

  def test_whoever_folds_steps_up_in_another_way_is_told
    folded = ->(text) { suite("how-to/print-the-plan.md" => "# Print the plan on a Mac\n\n#{text}\n").faults }

    ["<details>\n<summary>On Mac</summary>\n\nClick.\n\n</details>", "<details>\n<summary>More</summary>\n\nClick.\n\n</details>", "<details>\n\nClick.\n\n</details>"].each do |text|
      assert_match(/:3: steps for a device are folded up under it/, folded.call(text).first.to_s, text)
    end
    assert_match(/:3: `<\/details>` is missing below/, folded.call("<details>\n<summary>On a Mac</summary>\n\nClick.").first.to_s)
    assert_match(/:3: .*isn’t in the app/, folded.call("</details>").first.to_s)
  end

  def test_a_page_without_a_title_is_told_of
    assert_includes suite("how-to/print-the-plan.md" => "Choose Print.\n\n## Paper\n\nA4.\n").faults, "docs/how-to/print-the-plan.md:1: a page begins with its title, as `# Take an order`"
    assert_equal ["docs/how-to/bake.md: no device has it"], suite("how-to/bake.md" => "Bake.\n").faults
  end

  def test_help_that_is_out_of_date_is_told_of_whatever_became_of_it
    Dir.mktmpdir do |place|
      suite.write(place)

      assert_empty suite.out_of_date(place)
      File.write(File.join(place, "ipad/index.html"), " ", mode: "a")
      File.delete(File.join(place, "iphone/style.css"))
      File.write(File.join(place, "ipad/left-over.html"), "")

      assert_equal %w[ipad/index.html ipad/left-over.html iphone/style.css], suite.out_of_date(place)
      suite.write(place)

      assert_empty suite.out_of_date(place)
      assert_equal %w[ipad/index.html iphone/index.html mac/index.html], suite("README.md" => WRITTEN["README.md"].sub("Cakery Help", "Help")).out_of_date(place).grep(/html/).grep(/index/)
    end
  end

  # An app would otherwise show a help with nothing in it.
  def test_contents_without_a_page_are_no_help
    [{}, { "README.md" => "# Cakery Help\n\nSoon.\n" }].each { |files| assert_empty Suite.new(files).made }
    assert_empty(Suite.new("README.md" => "# Help\n\n**On a Mac:** [Print](how-to/print.md)\n", "how-to/print.md" => "# Print on a Mac\n\nNow.\n").made.keys.grep(/iphone|ipad/))
  end
end
