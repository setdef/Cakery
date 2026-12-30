# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# Somebody with a bakery of their own who is let into another's: both are on their device, apart.
require "minitest/autorun"
require "tmpdir"
require_relative "opened"
require_relative "filled_in"
require_relative "looking"
require_relative "fake_notifications"
require_relative "held_to_signatures"
require_relative "sharing_device"
require_relative "on_record"
require_relative "bakery_parts"
require_relative "order_parts"

class BakeriesTest < Minitest::Test
  HeldToSignatures.watch(Bakery::ViewModels)

  def setup
    @place = Dir.mktmpdir
    @cloud = FakeCloud.new
    @ada = SharingDevice.new(@cloud, File.join(@place, "Ada")).begin
    @ada.take_order("Ansel Birch")
    @ada.run
    @cloud.let_in("ada", "wren", :change)
    @history = FakeHistory.new
    open_app
    @opening.begin_with(:begin_empty)
    take_order("Lucian Marsh")
    @device.run
  end

  def teardown
    [@ada.folder, @bakery.keeper].each(&:close)
    FileUtils.remove_entry(@place)
  end

  def path = File.join(@place, "Wren")

  # What Wren's device shows, for whoever chose to hear of every pickup.
  def notifications = @notifications ||= FakeNotifications.new(-> { Time.now }, standing: :allowed, wishes: { "pickups" => true })
  def reminded_of = notifications.waiting.map { |one| OnRecord.order(@bakery.records, one.order).customer.name }

  # The app on Wren's device, from its start on. With a block, iCloud has yet to answer.
  def open_app(&waiting)
    @bakery&.keeper&.close
    @bakeries = Bakery::Bakeries.new(path) { |membership| @device = FakeCloud::Device.new(@cloud, "wren", host: membership&.owner) }
    @bakery = Bakery::OpenBakery.new(@bakeries.keeper, sample: ->(_shop) {}, bakeries: @bakeries, invitations: @invitations ||= FakeCloud::Invitations.new(@cloud, "wren"), reminders: Bakery::RemindStaff.new(notifications, Bakery::Presenters::ElsewherePresenter.new))
    @opening = Opened.new(Bakery::Opening.new(@bakery, presenters: Bakery::Presenters::Mac.new))
    @ended = 0
    @opening.when_ended { @ended += 1 }
    show(&waiting)
  end

  # Opens whichever bakery it is, as the screens do.
  def show
    assert_nil @opening.open
    @opening.sharing.first.start { nil }
    block_given? ? yield : @device.run
  end

  # Opens the invitation to Ada's bakery, and gives what the app says of it.
  def accept(name = "Ada’s Bakery", owner: "ada", may: :change)
    told = []
    @opening.accept(FakeCloud::Invitations::Invitation.new(owner, name, may)) { |notice| told << notice }
    told
  end

  # The bakery of another's is not theirs to begin, so they go in, and wait there for what is in it.
  { "answers_too_late" => ->(opening, _device) { opening.sharing.first.stop_looking }, "can_not_be_reached" => ->(_opening, device) { (device.online = false) || device.run } }.each do |what, no_word|
    define_method(:"test_a_guest_is_not_asked_how_to_begin_when_icloud_#{what}") do
      open_app
      accept
      heard = []

      assert_nil @opening.open
      controller, sharing = @opening.sharing
      controller.start { heard << sharing.beginning }
      no_word.call(@opening, @device)

      assert_equal [nil], heard
    end
  end

  def join(...)
    assert_equal [nil], accept(...)
    show
  end

  # Its owner lets whoever has this device only look from now on.
  def only_look
    @cloud.let_in("ada", "wren", :look)
    @opening.sharing.first.look_again(at_once: true)
    @device.run
  end

  def go_to(id) = @opening.go_to(id) || show
  def house = @opening.house(@history) { |notice| flunk(notice.text) }
  def take_order(name) = OrderParts.take(@bakery.records, history: @history).call(customer: Bakery::Customer.new(name:), allergy_free: true)
  def names = @bakery.records.orders.all.map { |order| order.customer.name }.sort
  def places = @opening.places.map { |one| [one.name, one.here] }
  def files = Dir[File.join(path, "**", "*")].select { |file| File.file?(file) }.map { |file| File.read(file) }.join

  def test_whoever_was_never_let_in_anywhere_has_nothing_to_choose
    assert_empty @opening.places
    assert_nil @opening.word
    assert @opening.copyable
    refute_path_exists File.join(path, Bakery::Bakeries::OTHERS)
  end

  # A window asks before the bakery is open whether that takes long, and opening it is what takes long.
  def test_whoever_asks_how_it_stands_opens_nothing
    open_app
    house.settings.first.name("Wren’s Cakes")
    join
    go_to(nil)
    @bakery.keeper.close
    bakeries = Bakery::Bakeries.new(path)
    keeper = bakeries.keeper
    keeper.define_singleton_method(:records) { raise "somebody opened it" }
    @opening = Opened.new(Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: nil, bakeries:), presenters: Bakery::Presenters::Mac.new))

    assert_equal [["Wren’s Cakes", true], ["Ada’s Bakery", false]], places
    refute_predicate @opening, :open?
  end

  def test_both_bakeries_are_there_and_apart
    house.settings.first.name("Wren’s Cakes")
    join

    assert_equal ["Ansel Birch"], names
    assert_equal [["Wren’s Cakes", false], ["Ada’s Bakery", true]], places
    refute @opening.copyable
    take_order("Imogen Vale")
    @device.run
    go_to(nil)

    assert_equal ["Lucian Marsh"], names
    assert_equal [["Wren’s Cakes", true], ["Ada’s Bakery", false]], places
    go_to(@opening.places.last.id)

    assert_equal ["Ansel Birch", "Imogen Vale"], names
    @ada.look

    assert_equal ["Ansel Birch", "Imogen Vale"], @ada.names
    texts = %w[ada wren].map { |owner| @cloud.account(owner).records.values.map(&:last).join }

    assert_equal [false, true, true, false], texts.flat_map { |text| [text.include?("Lucian"), text.include?("Imogen")] }
  end

  def test_the_app_opens_the_bakery_that_somebody_was_in
    join
    open_app

    assert_equal ["Ansel Birch"], names
    go_to(nil)
    open_app

    assert_equal ["Lucian Marsh"], names
  end

  # Offline meanwhile, and with something that the bakery never got.
  def test_whoever_is_taken_out_has_nothing_left_of_it_and_hears_what_got_lost
    join
    @device.online = false
    take_order("Too Late")
    @cloud.let_in("ada", "wren", nil)
    @device.online = true
    @opening.sharing.first.look_again(at_once: true)
    @device.run

    assert_equal 1, @ended
    ["Ansel", "Too Late"].each { |word| refute_includes files, word }
    show

    assert_equal ["Lucian Marsh"], names
    assert_empty @opening.places
    notice = @opening.word

    assert_equal "You’re No Longer in “Ada’s Bakery”", notice.title
    assert_match(/tell them if it matters:\n\nNew Order, \w{3}, /, notice.text)
    assert_nil @opening.word
  end

  # Whoever was taken out has yet to say how to begin theirs, or opens it only later.
  def test_only_the_bakery_that_is_open_reminds_somebody
    assert_equal ["Lucian Marsh"], reminded_of
    join

    assert_equal ["Ansel Birch"], reminded_of
    @cloud.let_in("ada", "wren", nil)
    @opening.sharing.first.look_again(at_once: true)
    @device.run

    assert_equal [1, []], [@ended, reminded_of]
    show

    assert_equal ["Lucian Marsh"], reminded_of
  end

  def test_whoever_is_taken_out_while_the_app_is_closed_hears_it_as_it_opens
    join
    @cloud.let_in("ada", "wren", nil)
    open_app

    assert_equal 1, @ended
    refute_includes files, "Ansel"
    open_app

    assert_equal ["Lucian Marsh"], names
    refute_includes @opening.word.text, "tell them"
  end

  # Ruby takes a file for US-ASCII in an app that the Finder or the Home Screen opened.
  def test_a_name_with_other_letters_is_read_where_ruby_has_no_locale
    before = [Encoding.default_external, $VERBOSE]
    $VERBOSE = nil
    Encoding.default_external = Encoding::US_ASCII
    join
    @cloud.let_in("ada", "wren", nil)
    open_app
    show

    assert_equal "You’re No Longer in “Ada’s Bakery”", @opening.word.title
  ensure
    Encoding.default_external, $VERBOSE = before
  end

  # The program can end in the middle of deleting it all.
  def test_what_the_end_of_the_program_left_of_a_bakery_goes_at_the_next_start
    join
    File.delete(File.join(@bakery.keeper.path, Bakery::Membership::FILE))
    open_app

    assert_equal ["Lucian Marsh"], names
    refute_includes files, "Ansel"
  end

  # An invitation has no name of the bakery, and its owner can give it another at any time.
  def test_a_bakery_goes_by_the_name_that_its_owner_gave_it
    join("")

    assert_equal "Another Bakery", places.last.first
    BakeryParts.set_up(@ada.records, history: @history).rename("Birch and Daughter")
    @ada.run
    @opening.sharing.first.look_again(at_once: true)
    @device.run
    go_to(nil)

    assert_equal [["Bakery", true], ["Birch and Daughter", false]], places
  end

  # They stay in the bakery, so nothing of it goes but what nobody else has.
  def test_whoever_may_only_look_by_now_hears_what_got_lost_even_after_the_app_was_closed
    join
    @device.online = false
    take_order("Too Late")
    @cloud.let_in("ada", "wren", :look)
    @device.online = true
    @opening.sharing.first.look_again(at_once: true)
    @device.run
    open_app

    assert_equal ["Ansel Birch"], names
    notice = @opening.word

    assert_equal "You Can Only Look at “Ada’s Bakery” Now", notice.title
    assert_match(/New Order, /, notice.text)
    assert_nil @opening.word
  end

  def test_whoever_leaves_has_nothing_left_of_it_and_is_told_nothing
    join

    assert_equal "Leave “Ada’s Bakery”?", @opening.before_leaving.title
    told = []
    @opening.leave { |notice| told << notice }

    assert_equal [nil], told
    show

    assert_equal ["Lucian Marsh"], names
    refute_includes files, "Ansel"
    assert_nil @opening.word
    assert_nil @opening.before_leaving
    assert_nil @cloud.may("ada", "wren")
  end

  # The bakery would come back otherwise, or go on changing for somebody who thinks that they left.
  def test_whoever_leaves_without_a_network_is_still_in_it
    join
    @invitations.why = :later
    told = []
    @opening.leave { |notice| told << notice.title }

    assert_equal [["You Haven’t Left Yet"], ["Ansel Birch"]], [told, names]
    @invitations.why = :gone
    @opening.leave { |notice| told << notice }

    assert_nil told.last
    refute_includes files, "Ansel"
  end

  def test_whoever_cannot_come_in_hears_why_and_stays_where_they_are
    @cloud.delete("ada")

    assert_equal [["You Aren’t in the Bakery", "The bakery’s owner has taken the invitation back, or no longer shares the bakery."]], accept.map { |notice| notice.to_h.values_at(:title, :text) }
    Bakery::WorkTogether::REASONS.each do |why|
      @invitations.why = why
      notice, = accept

      refute_match(/%|CloudKit|record|share |sync|zone/i, notice.to_h.values_at(:title, :text).join(" ").delete("’"))
    end
    @invitations.why = nil

    assert_equal ["Lucian Marsh"], names
    assert_empty @opening.places
  end

  # iCloud's own reasons, each with words, so that nobody meets an app that fails while it says why.
  def test_there_are_words_for_every_reason_that_icloud_gives
    kinds = File.read(File.expand_path("../lib/storage/icloud/invitations.rb", __dir__))[/REASONS = \{.*?\}/m].scan(/=> :(\w+)/).flatten.map(&:to_sym) | %i[later yours disk]

    assert_equal kinds.sort, Bakery::WorkTogether::REASONS.sort
    assert_equal kinds.sort, Bakery::Presenters::ICloudPeoplePresenter::NOT_IN.keys.sort
    controller, people = @opening.people
    kinds.each do |why|
      controller.not_invited(why)

      refute_empty people.not_invited.text
    end
  end

  # Who is in the bakery that is open.
  def here = Looking.at(@opening.people)

  def test_an_owner_sees_who_is_in_the_bakery_and_what_each_may_do
    everyone = -> { here.everyone.map { |one| [one.name, one.role] } }

    assert_equal [[%w[You Owner]], "Invite People", nil], [everyone.call, here.invite, here.about_ending]
    assert_equal [false, nil], [here.together, here.place]
    @cloud.let_in("wren", "ada", :change)
    @cloud.let_in("wren", "fern", :look)
    @opening.sharing.first.look_again(at_once: true)
    @device.run
    @bakery.records.write("Name People", { %w[person ada] => { "here" => true, "name" => "Ada Birch" } })

    assert_equal [%w[You Owner], ["Ada Birch", "Can change the bakery"], ["Somebody without a name yet", "Can only look"]], everyone.call
    assert_equal [true, true, "Invite or Take Out"], [here.together, here.nameless, here.invite]
    assert_includes here.about_ending, "goes from the others’ devices"
    join

    assert_equal [[["You", "Can change the bakery"], ["Somebody without a name yet", "Owner"]], nil], [everyone.call, here.about_ending]
  end

  def test_an_owner_hears_what_an_invitation_shows_and_can_invite_once_all_of_it_is_in_icloud
    people = FilledIn.new(@opening.people)

    assert_equal [true, true, nil], [people.shown, people.owner, people.hindrance]
    ["name", "phone number", "allergies"].each { |word| assert_includes people.about_inviting, word }
    @device.online = false
    take_order("Imogen Vale")
    @opening.sharing.first.look_again(at_once: true)
    @device.run

    assert_includes people.hindrance, "network"
  end

  def test_a_guest_invites_nobody_and_says_what_the_others_call_them
    refute here.nameless
    join
    people = FilledIn.new(@opening.people)

    assert_equal [false, true], [people.owner, people.nameless]
    assert_equal [true, %w[Bakery ada]], [people.together, people.place]
    people.name = "Wren Vale"
    @device.run
    @ada.look

    assert_equal ["Wren Vale", false, "Wren Vale"], [people.name, people.nameless, @ada.records.staff.people["wren"].name]
  end

  # Whatever a screen turns off by these is off for them.
  def test_whoever_may_only_look_finds_nothing_that_they_could_change
    join
    id = @bakery.records.orders.all.first.id

    assert_equal [true, true, nil], [Looking.at(house.at_work).may_change, Looking.at(house.form(id)).editable, Looking.at(house.at_work).why_not]
    @cloud.let_in("ada", "wren", :look)
    @opening.sharing.first.look_again(at_once: true)
    @device.run
    order = Looking.at(house.order(id))

    assert_equal [false, false, false, false], [Looking.at(house.at_work).may_change, Looking.at(house.form(id)).editable, order.payable, BakeryParts.forgetting(house, id).possible]
    assert_equal ["You can look at this bakery, and not change it."] * 2, [order.hindrance, order.next_step]
    assert_includes Looking.at(house.at_work).why_not, "owner can let you"
  end

  # An empty list says what to do first only to somebody who can do it.
  def test_whoever_may_only_look_is_offered_nothing_that_they_can_not_do
    join
    records = BakeryParts.empty
    bakery = Bakery::House.new(records, history: @history, presenters: Bakery::Presenters::Mac.new)
    empty = -> { %i[book order_search recipes customers showpieces dates].map { |list| Looking.at(bakery.public_send(list)).nothing } }
    offered = empty.call
    id = @bakery.records.orders.all.first.id
    acts = -> { Looking.at(house.oven).then { |oven| [oven.takes.include?(id), oven.ready, Looking.at(house.plan).movable] } }

    assert_operator offered.sum { |nothing| nothing.acts.size }, :>, 5
    assert_equal [true, true, true], acts.call
    only_look
    OnRecord.book(records).may_change = false

    assert_equal [], empty.call.flat_map(&:acts)
    assert_equal offered.map(&:title), empty.call.map(&:title)
    assert_equal [false, false, false], acts.call
    refute_includes Looking.at(house.oven).empty.text, "Drag"
    controller, orders = house.book
    controller.look_for("no such cake")

    assert_equal [:end_search], orders.nothing.acts
  end

  # Whatever else there is to say of iCloud, such as that there is no network.
  def test_whoever_may_only_look_sees_that_wherever_they_are
    join

    assert_nil Looking.at(house.sharing).headline
    refute_includes Looking.at(house.today).note, "look"
    only_look
    @device.online = false
    @opening.sharing.first.look_again(at_once: true)
    @device.run

    assert_equal "You Can Only Look at This Bakery", Looking.at(house.sharing).headline
    assert_match(/, \w{3} \d+, only to look at\z/, Looking.at(house.today).note)
  end

  # iCloud can answer what the app asked as it opened once the bakery is gone from here.
  def test_an_answer_that_comes_after_somebody_left_finds_nobody_there
    join
    open_app { nil }
    asked = @device
    @opening.leave { |notice| assert_nil notice }
    asked.run

    assert_empty Dir.children(File.join(path, Bakery::Bakeries::OTHERS))
    assert_equal 0, @ended
  end

  def test_whoever_is_let_in_again_has_it_again
    join
    @cloud.let_in("ada", "wren", nil)
    open_app
    show
    join(may: :look)

    assert_equal ["Ansel Birch"], names
    refute_predicate @bakery.records.staff, :may_change?
  end
end
