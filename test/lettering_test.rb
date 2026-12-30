# frozen_string_literal: true

# How a message is kept with the look of its words, and what becomes of that on other devices.
require "json"
require "minitest/autorun"
require_relative "order_parts"
require_relative "on_record"
require_relative "fake_history"
require_relative "worded"
require_relative "bakery_parts"
require_relative "../lib/main/core"

class LetteringTest < Minitest::Test
  include Worded

  Lettering = Bakery::Lettering
  Look = Bakery::Look
  RED = { "color" => [0.9, 0.2, 0.4], "size" => 1.5, "style" => ["bold"] }.freeze
  WREN = [["Happy Birthday ", {}], ["Wren", RED]].freeze

  def setup
    @time = Time.new(2027, 3, 1, 9)
    @mac, @phone = Array.new(2) { Bakery::Records.new(Bakery::Book.new(clock: -> { @time += 1 }), photos: Bakery::NoPhotos.new, clock: -> { @time }) }
    BakeryParts.beginning(@mac).call
    @id = OrderParts.take(@mac, history: FakeHistory.new).call(allergy_free: true)
    paint(@mac, *WREN)
    share
  end

  def share
    @phone.receive(@mac.changes)
    @mac.receive(@phone.changes)
  end

  def edit(records) = OrderParts::OneOrder.new(records, @id, history: FakeHistory.new)
  def paint(records, *pieces) = pieces.map(&:first).join.then { |message| edit(records).change_cake(message:, lettering: Lettering.of(pieces, message)) }
  # What a version of the app does that knows of the message alone.
  def write(records, **fields) = records.write("Change", { ["order", @id] => fields.transform_keys(&:to_s) })
  def pieces(lettering) = lettering.pieces.map { |piece| [piece.words, piece.look.to_field] }
  def look(records) = pieces(OnRecord.order(records, @id).cake.lettering)
  def reads(field, message) = pieces(Lettering.of(field, message))

  def test_another_device_has_the_message_with_its_look
    assert_equal WREN, look(@phone)
    assert_equal WREN, JSON.parse(JSON.generate(OnRecord.fields(@phone, "order", @id)["lettering"]))
    assert_equal "Happy Birthday Wren", OnRecord.fields(@phone, "order", @id)["message"]
  end

  def test_a_message_without_a_look_is_kept_as_ever
    paint(@mac, ["Farewell", {}])

    assert_equal ["Farewell", nil], OnRecord.fields(@mac, "order", @id).values_at("message", "lettering")
  end

  # A bakery opens with the cakes of years.
  def test_nothing_is_made_for_a_message_without_a_look_until_somebody_asks
    plain = Bakery::Cake.new(message: "Farewell")
    fields = Bakery::Forms.cake_fields(plain)

    assert_nil fields["lettering"]
    assert_nil Bakery::Forms.cake(fields) { Bakery::FLAVORS.fetch("Vanilla") }.given_lettering
    assert_equal plain, plain.with(lettering: Lettering.plain("Farewell"))
    assert_equal [["Farewell", {}]], pieces(plain.lettering)
  end

  def test_other_words_keep_the_look_of_those_that_stay
    assert_equal [["Happy Birthday Dear ", {}], ["Wren", RED]], reads(WREN, "Happy Birthday Dear Wren")
    assert_equal [["Happy Birthday Wrenna", {}]], reads(WREN, "Happy Birthday Wrenna")
    assert_equal [["Good Luck ", {}], ["Wren", RED]], reads(WREN, "Good Luck Wren")
    assert_equal [["Ha", RED], [" Ho Ha", {}]], reads([["Ha", RED], [" Ha", {}]], "Ha Ho Ha")
    assert_empty reads(WREN, "")
  end

  def test_an_older_version_that_changes_the_words_leaves_the_look_to_those_that_stay
    write(@phone, message: "Good Morning Wren")
    paint(@mac, ["Happy ", RED], ["Birthday ", {}], ["Wren", { "size" => 2.0 }])
    share

    [@mac, @phone].each { |records| assert_equal [["Good Morning ", {}], ["Wren", { "size" => 2.0 }]], look(records) }
  end

  def test_words_that_somebody_typed_stay_when_another_changes_the_look_apart
    paint(@phone, ["Happy Birthday ", {}], ["Robin", RED])
    paint(@mac, ["Happy ", RED], ["Birthday Wren", {}])
    share

    [@mac, @phone].each do |records|
      assert_equal "Happy Birthday Robin", OnRecord.order(records, @id).cake.message
      assert_equal [["Happy ", RED], ["Birthday Robin", {}]], look(records)
      assert_equal ["Somebody also chose another look of the message, on another device. Enter it again as it should be."], warnings_of(edit(records)).grep(/another device/)
    end
  end

  def test_a_lettering_that_this_version_can_not_read_shows_plain_and_stays
    ["pink", 7, {}, [["Wren"]], [["Wren", nil]], [[1, {}]]].each_with_index do |odd, at|
      write(@mac, message: "Happy Birthday Wren", lettering: odd)

      assert_equal [["Happy Birthday Wren", {}]], look(@mac), odd.inspect
      edit(@mac).change_cake(piping: 2 + (at % 2))
      edit(@mac).change_cake(message: "Farewell")

      assert_equal odd, OnRecord.fields(@mac, "order", @id)["lettering"]
    end
  end

  def test_a_part_of_a_look_that_this_version_can_not_read_stays_until_somebody_chooses_another
    { "size" => "large", "color" => [1, 0], "style" => "bold" }.each do |part, odd|
      write(@mac, message: "Happy Birthday Wren", lettering: [["Happy Birthday ", {}], ["Wren", { part => odd }]])
      edit(@mac).change_cake(message: "Farewell Wren")

      assert_equal [["Farewell ", {}], ["Wren", { part => odd }]], look(@mac)
    end
    form = OrderParts.cake_form(OrderParts.fill_in_cake(@mac, edit(@mac)))
    form.style_letters(9, 4, "italic", true)

    assert_equal ["Wren", { "style" => ["italic"] }], look(@mac).last
  end

  def test_what_somebody_types_looks_as_the_letter_before_it
    wren = Lettering.of(WREN, "Happy Birthday Wren")

    assert_equal [["Happy Birthday ", {}], ["Wrenna", RED]], pieces(wren.typed("Happy Birthday Wrenna"))
    assert_equal [["Happy Birthday dear ", {}], ["Wren", RED]], pieces(wren.typed("Happy Birthday dear Wren"))
    assert_equal [["Oh, Happy Birthday ", {}], ["Wren", RED]], pieces(wren.typed("Oh, Happy Birthday Wren"))
    assert_equal [["Happy Birthday ", {}], ["Wn", RED]], pieces(wren.typed("Happy Birthday Wn"))
    assert_equal [["Happy 🎂 ", {}], ["Wren", RED]], pieces(wren.typed("Happy 🎂 Wren"))
    assert_empty pieces(wren.typed(""))
    assert_equal [["A", {}]], pieces(Lettering.plain("").typed("A"))
  end

  def test_a_look_goes_on_some_letters_and_off_again
    form = OrderParts.cake_form(OrderParts.fill_in_cake(@mac, edit(@mac)))
    form.style_letters(0, 5, "bold", true)
    form.color_letters(0, 5, [0.0, 2.0, 0.0])
    form.style_letters(3, 5, "italic", true)
    form.style_letters(3, 5, "bold", false)
    form.size_letters(3, 5, 2.0)

    assert_equal [["Hap", { "color" => [0.0, 1.0, 0.0], "style" => ["bold"] }], ["py", { "color" => [0.0, 1.0, 0.0], "size" => 2.0, "style" => ["italic"] }],
                  [" Bi", { "size" => 2.0, "style" => ["italic"] }], ["rthday ", {}], ["Wren", RED]], look(@mac)
    form.color_letters(0, 19, nil)
    %w[bold italic].each { |name| form.style_letters(0, 19, name, false) }
    form.size_letters(0, 19, 2.0)

    assert_nil OnRecord.fields(@mac, "order", @id)["lettering"]
    assert_equal "Happy Birthday Wren", form.message
  end

  # As NSString counts them, 🎂 is two units, 🇫🇷 four, and 👩‍👩‍👧 eight.
  def test_a_place_in_a_message_is_where_a_text_view_has_it
    message = "🎂🇫🇷👩‍👩‍👧 Wren"
    paint(@mac, [message, {}])
    form = OrderParts.cake_form(OrderParts.fill_in_cake(@mac, edit(@mac)))
    form.style_letters(15, 4, "bold", true)

    assert_equal [["🎂🇫🇷👩‍👩‍👧 ", {}], ["Wren", { "style" => ["bold"] }]], look(@mac)
    form.size_letters(2, 4, 2.0)

    assert_equal [["🎂", {}], ["🇫🇷", { "size" => 2.0 }], ["👩‍👩‍👧 ", {}], ["Wren", { "style" => ["bold"] }]], look(@mac)
    assert_equal %w[🇫🇷 👩‍👩‍👧], form.pieces(2, 12).map(&:words)
  end

  def test_a_flag_is_never_cut_by_what_somebody_types
    flags = [["Vive la 🇫🇷", {}], ["🇫🇮", RED]]

    assert_equal [["Vive la 🇫🇷", {}], ["🇫🇮", RED]], pieces(Lettering.of(flags, "Vive la 🇫🇷🇫🇮"))
    assert_equal [["Vive la 🇫🇷🇫🇴", {}], ["🇫🇮", RED]], pieces(Lettering.of(flags, "Vive la 🇫🇷🇫🇮").typed("Vive la 🇫🇷🇫🇴🇫🇮"))
  end

  def test_who_types_on_the_cake_sees_what_is_kept
    form = OrderParts.cake_form(OrderParts.fill_in_cake(@mac, edit(@mac)))
    seen = form.look_saying("Happy Birthday Wrenna")
    form.message = "Happy Birthday Wrenna"

    assert_equal [["Happy Birthday ", false], ["Wrenna", true]], seen.pieces.map { |piece| [piece.words, piece.bold?] }
    assert_equal seen, form.look
  end

  # Each is one step to undo, and says what it was.
  def test_a_look_is_undone
    history = FakeHistory.new
    OrderParts.fill_in_cake(@mac, OrderParts::OneOrder.new(@mac, @id, history:)).paint(0, 5, size: 2.0)

    assert_equal "Change of Lettering", history.acts.last.first
    history.undo

    assert_equal WREN, look(@mac)
  end

  def test_what_a_later_version_adds_to_a_look_is_passed_on
    later = { "style" => %w[bold sparkling], "candles" => 3 }
    write(@mac, lettering: [["Happy Birthday ", {}], ["Wren", later]])
    edit(@mac).change_cake(message: "Farewell Wren")

    assert_equal [["Farewell ", {}], ["Wren", later]], OnRecord.fields(@mac, "order", @id)["lettering"]
  end

  def test_a_look_that_can_not_be_drawn_is_kept_and_drawn_as_far_as_it_can_be
    far = { "size" => 900, "color" => [4, -1, 0.5] }
    piece = Bakery::Presenters::LooksPresenter.new.pieces(Bakery::Telling.pieces(Lettering.of([["Wren", far]], "Wren"))).first

    assert_equal [1.0, 1.0, 0.0, 0.5], [piece.size, piece.color.red, piece.color.green, piece.color.blue]
    assert_equal [["Wren", far]], reads([["Wren", far]], "Wren")
  end

  def test_a_customer_who_is_forgotten_takes_the_lettering_along
    refute_includes Bakery::Forgetting::IMPERSONAL["order"], "lettering"
    assert_equal({ "lettering" => nil }, Bakery::Forgetting.new([[["order", @id], []]]).call(@mac.changes.last).writes[["order", @id]].slice("lettering").transform_values(&:value))
  end
end
