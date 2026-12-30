# frozen_string_literal: true

# What an app does with the bakery as a whole, before a screen is there: it opens or begins it,
# goes on after damage, and copies it. Most of it needs no file, since whatever keeps a bakery
# answers a few messages.
require "minitest/autorun"
require "tmpdir"
require_relative "opened"
require_relative "filled_in"
require_relative "looking"
require_relative "fake_history"
require_relative "held_to_signatures"
require_relative "bakery_parts"
require_relative "../lib/main/core"

HeldToSignatures.watch(Bakery::ViewModels)

class OpeningTest < Minitest::Test
  # Keeps a bakery in memory, and has the trouble that a test gives it.
  class InMemory
    attr_accessor :trouble
    attr_reader :told

    def initialize
      @told = []
      begin_anew
    end

    def records = trouble ? raise(trouble) : @records
    def sharing(_prepare, _named) = nil
    def takes_long? = false
    def prepare = (told << :prepare).count(:prepare) < 3
    def copyable? = true
    def lockable? = false
    def locked?(path) = path.end_with?(".age")
    def close = nil
    def path = "/Users/ada/Bakery"
    def aside = "Set Aside"
    def forget(*) = told << :forget
    def copy_to(path)
      raise trouble if trouble

      told << path
      Bakery::LongWork.new { |_turns| nil }
    end

    # Has nothing more to do as soon as it begins.
    def bring_back(copy, _password)
      raise Bakery::CannotOpen, :no_copy_in_folder unless copy == "good"

      yield
      told << copy
      Bakery::LongWork.new { |_turns| nil }
    end

    def go_on_without_damage = mend(:go_on_without_damage)

    def begin_anew
      @records = BakeryParts.empty
      mend(:begin_anew)
    end

    private

    def mend(how)
      told << how
      self.trouble = nil
    end
  end

  def setup
    @keeper = InMemory.new
    @history = FakeHistory.new
  end

  def opening(keeper = @keeper, **) = Opened.new(Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: Bakery::Sample.method(:visit)), **, presenters: Bakery::Presenters::Mac.new))
  def house(bakery) = bakery.house(@history) { |notice| flunk(notice.text) }
  def said(question) = [question.title, question.choices.map { |choice| question.name(choice) }]

  # Opens the bakery, and gives what the app says of it, and what it prints for a developer.
  def open_with(trouble, bakery = opening)
    @keeper.trouble = trouble
    question = nil
    _, printed = capture_io { question = bakery.open }
    [question, printed]
  end

  def test_whoever_has_no_bakery_yet_chooses_how_to_begin
    bakery = opening

    assert_nil bakery.open
    text = nil
    controller, sharing = bakery.sharing
    controller.start { text = sharing.beginning }

    assert_equal ["Welcome to Your Bakery", ["Look Around", "Begin Empty"]], said(bakery.welcome(text))
    assert_match(/\ALook around with sample orders/, bakery.welcome(text).text)
    assert_nil bakery.begin_with(:look_around)
    assert_equal ["11 orders", true], house(bakery).then { |house| [Looking.at(house.book).parts["All Orders"].words, Looking.at(house.settings).sample] }
  end

  # What arrived later would go into a file that is closed by then, or into another bakery.
  def test_a_photo_that_is_on_its_way_is_left_before_a_copy_takes_the_bakery_s_place
    bakery = opening
    bakery.open
    bakery.begin_with(:look_around)
    draft = FilledIn.new(house(bakery).draft)
    stops = 0
    draft.bring_photo(Class.new { define_method(:bring) { |&_arrived| nil } and define_method(:stop) { stops += 1 } }.new)
    bakery.bring_back("good")

    assert_equal [1, nil], [stops, draft.part(:photo).coming]
  end

  def test_an_empty_bakery_has_what_every_bakery_begins_with
    bakery = opening
    bakery.open
    bakery.begin_with(:begin_empty)

    assert_equal [5, 0], house(bakery).then { |house| [Looking.at(house.recipes).flavors.size, Looking.at(house.book("All Orders")).lines.size] }
  end

  def test_a_full_disk_stops_a_beginning_and_is_said
    bakery = opening
    bakery.open
    @keeper.trouble = Bakery::NotKept.new(:not_saved, "No space left on device")

    assert_equal ["The change couldn’t be saved: No space left on device.", [:again]], bakery.begin_with(:begin_empty).then { |question| [question.text, question.choices] }
  end

  def test_damage_is_said_and_somebody_can_go_on_without_it
    bakery = opening(reachable: true)
    question, printed = open_with(Bakery::Damaged.new([7], []), bakery)

    assert_equal [["The bakery can’t open.", ["Bring Back a Copy", "Go On Without"]], ""], [said(question), printed]
    assert_equal "One line of the bakery’s file can’t be read. Nothing has been changed. You can bring back a copy, or go on without the change that it had. The file as it is now goes into the folder “Set Aside”.", question.text
    assert_nil bakery.answer(:go_on)
    assert_equal :go_on_without_damage, @keeper.told.last
  end

  def test_an_owner_who_can_not_get_at_the_folder_hears_nothing_of_it
    question, = open_with(Bakery::Damaged.new([7, 9], []))

    assert_match(/without the changes that they had\. The file as it is now is set aside\.\z/, question.text)
    assert_equal [nil, "/Users/ada/Bakery"], [opening.place, opening(reachable: true).place]
  end

  def test_a_file_that_the_app_can_not_make_sense_of_makes_room_for_an_empty_bakery
    bakery = opening
    question, printed = open_with(Bakery::NotUnderstood.new, bakery)

    assert_equal ["The bakery can’t open.", ["Bring Back a Copy", "Begin Empty"]], said(question)
    assert_match(/NotUnderstood/, printed)
    assert_nil bakery.answer(:begin_anew)
  end

  def test_what_can_pass_is_tried_again
    bakery = opening
    question, = open_with(Bakery::InUse.new, bakery)

    assert_equal [["The bakery can’t open.", ["Try Again"]], "The bakery is open already."], [said(question), question.text]
    assert_equal "The bakery is open already.", bakery.answer(:again).text
    @keeper.trouble = nil

    assert_nil bakery.answer(:again)
  end

  def test_a_fault_that_nobody_foresaw_is_said_too
    question, printed = open_with(RuntimeError.new("a fault"), opening(reachable: true))

    assert_equal [["The bakery can’t open.", ["Try Again"]], "Something went wrong in the app. All that you entered is still there, in “/Users/ada/Bakery”."], [said(question), question.text]
    assert_match(/a fault/, printed)
    capture_io { assert_equal "Something went wrong in the app. All that you entered is still there.", opening.fault(RuntimeError.new).text }
  end

  def test_a_copy
    bakery = opening
    bakery.open

    assert_equal ["Bakery 2027-03-01", [false, nil], "/Desktop"], [bakery.copy_name(Date.new(2027, 3, 1)), bakery.copy_to("/Desktop").then { |copy| [copy.begin, copy.trouble] }, @keeper.told.last]
    assert_equal ["Bring back “March”?", "It takes the place of what you have now, which is set aside. You can’t undo this."], bakery.before_bringing_back("March").to_h.values_at(:title, :text)
    assert_equal ["The copy wasn’t brought back.", "That folder has no copy of a bakery that this version of the app knows. A later version of the app may have made it. If so, update the app to open it. Nothing has changed."], bakery.bring_back("bad").trouble.to_h.values_at(:title, :text)
    assert_predicate bakery, :open?
    copy = bakery.bring_back("good")

    assert_equal ["Bringing Back the Copy", false, nil, false], [copy.title, copy.begin, copy.trouble, bakery.open?]
    @keeper.trouble = Bakery::NotKept.new(:no_copy_made, "No space left on device")

    assert_equal ["There is no copy.", "The copy couldn’t be made: No space left on device."], bakery.copy_to("/Desktop").trouble.to_h.values_at(:title, :text)
  end

  # Goes on until there is no more to do, as a screen does between two turns of somebody's.
  def finish(copy) = copy.tap { nil while copy.go_on }

  def lock(bakery, path, password)
    controller, _shown, lock = bakery.new_password
    controller.first(password)
    controller.again(password)
    finish(CopySeen.new(lock.call(path)))
  end

  def test_a_copy_that_a_password_locks_comes_back_with_it_alone
    in_a_folder do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)
      path = File.join(File.dirname(keeper.path), bakery.locked_copy_name(Date.new(2027, 3, 1)))
      locked = lock(bakery, path, "crème brûlée")

      assert_equal ["Bakery 2027-03-01.age", nil, 1.0], [File.basename(path), locked.trouble, locked.done]
      assert_equal [true, false], [path, keeper.path].map { |one| !bakery.ask_password(one).nil? }
      wrong = finish(bakery.bring_back(path, "creme brulee"))

      assert_equal [true, "The copy wasn’t brought back.", "The password is wrong, or the file is damaged."], [wrong.wrong_password, *wrong.trouble.to_h.values_at(:title, :text)]
      assert_equal [true, 11], [bakery.open?, keeper.records.orders.all.size]
      right = finish(bakery.bring_back(path, "crème brûlée"))

      assert_equal [false, nil, false, nil, 11], [right.wrong_password, right.trouble, bakery.open?, bakery.open, keeper.records.orders.all.size]
    end
  end

  # Runs the block as in an app without the gem that judges a password.
  def without_a_judge
    judge = Bakery::JudgePassword.singleton_class
    judge.alias_method(:really_possible?, :possible?)
    judge.define_method(:possible?) { false }
    yield
  ensure
    judge.alias_method(:possible?, :really_possible?)
    judge.remove_method(:really_possible?)
  end

  def test_an_app_that_can_not_judge_a_password_opens_a_locked_copy_all_the_same
    in_a_folder do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)
      path = "#{keeper.path}.age"
      lock(bakery, path, "tart")

      assert_equal [true, true], [bakery.lockable, bakery.opens_locked]
      without_a_judge do
        assert_equal [false, true], [bakery.lockable, bakery.opens_locked]
        assert_equal [nil, nil, 11], [finish(bakery.bring_back(path, "tart")).trouble, bakery.open, keeper.records.orders.all.size]
      end
    end
  end

  def test_a_file_that_is_damaged_takes_no_other_password
    in_a_folder do |keeper, bakery|
      bakery.open
      path = "#{keeper.path}.age"
      lock(bakery, path, "tart")
      File.truncate(path, File.size(path) - 1)
      copy = finish(bakery.bring_back(path, "tart"))

      assert_equal [false, "The file is damaged, or a part of it is missing. Nothing has changed."], [copy.wrong_password, copy.trouble.text]
    end
  end

  # An invitation can come while a copy is on its way, and somebody can choose another copy.
  def test_what_takes_the_place_of_a_copy_on_its_way_ends_that
    Dir.mktmpdir do |place|
      bakeries = Bakery::Bakeries.new(File.join(place, "Bakery"))
      bakery = Opened.new(Bakery::Opening.new(Bakery::OpenBakery.new(bakeries.keeper, sample: nil, bakeries:), presenters: Bakery::Presenters::Mac.new))
      bakery.open
      path = File.join(place, "Copy.age")
      lock(bakery, path, "tart")
      first = bakery.bring_back(path, "tart")
      second = bakery.bring_back(path, "tart")

      assert_equal [false, 0.0, true], [first.go_on, first.done, second.go_on]
      bakery.go_to(nil)

      assert_equal [false, 0.0], [second.go_on, second.done]
    ensure
      bakeries.keeper.close
    end
  end

  def test_a_locked_copy_can_come_back_in_the_place_of_a_damaged_bakery
    in_a_folder do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)
      path = "#{keeper.path}.age"
      lock(bakery, path, "tart")
      keeper.close
      File.write(File.join(keeper.path, Bakery::Journal::NAME), "?\n", mode: "a")

      assert_equal %i[bring_back go_on], bakery.open.choices
      assert_equal [nil, nil, 11], [finish(bakery.bring_back(path, "tart")).trouble, bakery.open, keeper.records.orders.all.size]
    end
  end

  # A copy whose work a test does by itself.
  def test_a_screen_shows_how_far_a_copy_is
    work = Struct.new(:done, :result, :stopped) { def stop = self.stopped = true }.new(0.0)
    @keeper.define_singleton_method(:lock_copy) { |_path, _password| work }
    bakery = opening
    bakery.open
    controller, form, lock = bakery.new_password
    controller.first("tart")
    controller.again("tart")
    copy = CopySeen.new(lock.call("/Desktop/Copy.age"))
    controller.look

    refute form.complete, "nothing of the password stays"
    said = [copy.title, copy.words]
    work.done = 0.379
    said << copy.words
    copy.stop

    assert_equal ["Locking the Copy", "Working on the password…", "37% done"], said
    assert work.stopped
  end

  def test_a_copy_that_can_not_be_locked_says_why
    @keeper.define_singleton_method(:lock_copy) { |_path, _password| raise Bakery::NotKept.new(:no_copy_made, "No space left on device") }
    bakery = opening
    bakery.open
    copy = CopySeen.new(bakery.new_password.last.call("/Desktop/Copy.age"))

    assert_equal [false, "There is no copy.", "The copy couldn’t be made: No space left on device."], [copy.go_on, *copy.trouble.to_h.values_at(:title, :text)]
  end

  # The screens ask again and again whether there is more to do, also after a fault.
  def test_a_fault_while_a_copy_is_locked_is_never_taken_for_a_copy
    faults = [ArgumentError.new("nobody foresaw this")]
    @keeper.define_singleton_method(:lock_copy) { |_path, _password| Struct.new(:faults) { def go_on = faults.empty? ? false : raise(faults.shift)
                                                                    def done = 0.0 }.new(faults) }
    bakery = opening
    bakery.open
    copy = nil
    _, printed = capture_io do
      copy = CopySeen.new(bakery.new_password.last.call("/Desktop/Copy.age"))
      2.times { refute copy.go_on }
    end

    assert_equal ["There is no copy.", "Something went wrong in the app."], copy.trouble.to_h.values_at(:title, :text)
    assert_match(/nobody foresaw this/, printed)
  end

  # What gets a copy from iCloud, as long as a test says. `call` gives it once.
  Fetching = Struct.new(:more, :files, :stopped, :trouble) do
    def go_on = trouble ? raise(Bakery::CannotOpen.new(:not_brought, trouble)) : more
    def stop = self.stopped = true
  end

  def with_fetching(fetching)
    asked = []
    in_a_folder(fetching: ->(path) { (asked << path) && fetching }) do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)
      yield keeper, bakery, asked
    end
  end

  def test_a_folder_that_has_yet_to_come_does_so_before_the_bar_begins
    with_fetching(fetching = Fetching.new(true)) do |keeper, bakery, asked|
      path = "#{keeper.path} Copy"
      finish(bakery.copy_to(path))

      assert_nil bakery.fetch(path)
      copy = bakery.bring_back(path)
      said = [copy.go_on, copy.words]
      fetching.files = [12, 300]

      assert_equal [true, "Waiting for iCloud…", "12 of 300 files are here", 0.0, [path]], [*said, copy.words, copy.done, asked]
      fetching.more = false

      assert_equal [true, "0% done"], [copy.go_on, copy.words]
      assert_equal [nil, 1.0, nil, 11], [finish(copy).trouble, copy.done, bakery.open, keeper.records.orders.all.size]
    end
  end

  def test_a_file_that_has_yet_to_come_does_so_before_anybody_types_its_password
    with_fetching(fetching = Fetching.new(true)) do |keeper, bakery|
      path = "#{keeper.path}.age"
      lock(bakery, path, "tart")
      copy = bakery.fetch(path)

      assert_equal ["Getting the Copy from iCloud", true, "Waiting for iCloud…"], [copy.title, copy.go_on, copy.words]
      fetching.more = false

      assert_equal [false, nil, true], [copy.go_on, copy.trouble, bakery.open?]
    end
  end

  def test_a_copy_that_can_not_come_or_that_somebody_stops_changes_nothing
    with_fetching(fetching = Fetching.new(true)) do |keeper, bakery|
      path = "#{keeper.path} Copy"
      finish(bakery.copy_to(path))
      copy = bakery.bring_back(path)
      copy.stop

      assert_equal [true, true, 11], [fetching.stopped, bakery.open?, keeper.records.orders.all.size]
      fetching.trouble = "There is no network."

      assert_equal ["The copy wasn’t brought back.", "iCloud couldn’t bring it. There is no network. Nothing has changed."], finish(bakery.bring_back(path)).trouble.to_h.values_at(:title, :text)
      assert_equal [true, 11], [bakery.open?, keeper.records.orders.all.size]
    end
  end

  # Whoever sends a file, and its password, can have written anything in it.
  def test_a_copy_that_begins_with_nonsense_is_refused_and_the_bakery_stays_open
    in_a_folder do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)
      copy = "#{keeper.path} Copy"
      FileUtils.mkdir_p(copy)
      ["{}", "[]", '{"bakery":"one"}', '{"bakery":null}'].each do |first|
        File.write(File.join(copy, Bakery::Journal::NAME), "#{format('%08x', Zlib.crc32(first))} #{first}\n")

        assert_match(/can’t read. A later version.* Nothing has changed.\z/, finish(bakery.bring_back(copy)).trouble.text, first)
        assert_equal [true, 11], [bakery.open?, keeper.records.orders.all.size]
      end
    end
  end

  def test_a_file_that_nobody_may_read_says_so
    in_a_folder do |keeper, bakery|
      bakery.open
      path = "#{keeper.path}.age"
      lock(bakery, path, "tart")
      File.chmod(0, path)

      refute_nil bakery.ask_password(path)
      assert_match(/Permission denied/, finish(bakery.bring_back(path, "tart")).trouble.text)
    end
  end

  def test_a_file_that_takes_a_key_is_not_asked_for_another_password
    in_a_folder do |keeper, bakery|
      bakery.open
      path = "#{keeper.path}.age"
      FileUtils.cp(File.join(__dir__, "age", "stream_no_nonce"), path)
      File.binwrite(path, File.binread(path).split("\n\n", 2).last)
      opened = finish(bakery.bring_back(path, "tart"))

      assert_equal [false, "That file was locked with a key, and not with a password. #{Bakery::Presenters::ReasonsPresenter::LATER} Nothing has changed."], [opened.wrong_password, opened.trouble.text]
    end
  end

  def test_a_new_password_is_typed_twice_and_may_be_easy
    bakery = opening
    bakery.open
    controller, form = bakery.new_password
    typed = lambda do |first, again|
      controller.first(first)
      controller.again(again)
      controller.look
      [form.complete, !form.why_not.nil?, !form.warning.nil?]
    end

    assert_equal [false, false, false], typed.call("", "")
    assert_equal [false, false, true], typed.call("tart", "ta")
    assert_equal [false, true, true], typed.call("tart", "te")
    assert_equal [true, false, true], typed.call("tart", "tart")
    assert_equal [false, true, true], typed.call("tart", "tarts")
    assert_equal [true, false, false], typed.call("violin gravel osprey teapot", "violin gravel osprey teapot")
    assert_equal [true, false], typed.call("cr\u00E8me", "cre\u0300me").first(2)
    controller.let_go
    controller.look

    refute form.complete
  end

  # What somebody would try first who knows whose copy it is.
  def test_the_name_of_the_bakery_is_easy_to_guess
    judge = Bakery::JudgePassword.new(["Zqxvbrkwjdplmt Cakes"])

    assert judge.too_easy?("zqxvbrkwjdplmt")
    refute Bakery::JudgePassword.new([]).too_easy?("zqxvbrkwjdplmt")
  end

  # The gem takes more than a second for one of these, and somebody goes on typing.
  def test_only_the_beginning_of_a_very_long_password_is_judged
    letters = Array.new(400) { |at| (33 + (at * 37 % 90)).chr }.join
    judge = Bakery::JudgePassword.new([])
    judge.too_easy?("tart")
    before = Process.clock_gettime(Process::CLOCK_THREAD_CPUTIME_ID)

    refute judge.too_easy?(letters)
    assert_operator Process.clock_gettime(Process::CLOCK_THREAD_CPUTIME_ID) - before, :<, 0.5
  end

  def test_a_change_that_can_not_be_kept_is_said
    bakery = opening
    bakery.open
    bakery.begin_with(:begin_empty)
    heard = []
    house = bakery.house(@history) { |notice| heard << notice }
    @keeper.records.instance_variable_get(:@book).define_singleton_method(:write) { |*, **| raise Bakery::NotKept.new(:not_saved, "No space left on device") }
    house.settings.first.name("Crumb & Co.")

    assert_equal [["Your last change wasn’t saved.", "The change couldn’t be saved: No space left on device. The bakery is as it was before."]], heard.map { |notice| notice.to_h.values_at(:title, :text) }
  end

  # The same with a folder, as each app keeps it.
  def in_a_folder(**)
    Dir.mktmpdir do |place|
      keeper = Bakery::Keeper.new(File.join(place, "Bakery"))
      yield keeper, Opened.new(Bakery::Opening.new(Bakery::OpenBakery.new(keeper, sample: Bakery::Sample.method(:visit), **), presenters: Bakery::Presenters::Mac.new))
    ensure
      keeper.close
    end
  end

  def test_what_a_quick_opening_takes_is_done_a_little_at_a_time
    bakery = opening
    bakery.open

    assert_equal([true, true, false], Array.new(3) { bakery.prepare })
  end

  def test_a_folder_opens_again_after_damage_and_after_a_copy_that_is_no_good
    in_a_folder do |keeper, bakery|
      bakery.open
      bakery.begin_with(:look_around)

      refute_nil finish(bakery.bring_back(File.dirname(keeper.path))).trouble
      assert_predicate bakery, :open?
      copy = File.join(File.dirname(keeper.path), "Copy")

      assert_nil finish(bakery.copy_to(copy)).trouble
      keeper.close
      File.write(File.join(keeper.path, Bakery::Journal::NAME), "?\n", mode: "a")

      assert_equal %i[bring_back go_on], bakery.open.choices
      assert_nil bakery.answer(:go_on)
      assert_equal [nil, nil, 11], [finish(bakery.bring_back(copy)).trouble, bakery.open, keeper.records.orders.all.size]
    end
  end

  def test_a_folder_that_makes_no_sense_begins_anew
    in_a_folder do |keeper, bakery|
      Bakery::Journal.write(File.join(keeper.path, Bakery::Journal::NAME), [Bakery::Change.new(id: "x", at: 1, act: "A", writes: { %w[order o1] => { "here" => Bakery::Write.new(true, []) } })])
      question = nil
      capture_io { question = bakery.open }

      assert_equal %i[bring_back begin_anew], question.choices
      assert_nil bakery.answer(:begin_anew)
      assert_empty keeper.records.orders.all
      assert_equal 1, Dir[File.join(keeper.path, keeper.aside, "*")].size
    end
  end

  # A screen that somebody meets with a worry leads to the page about it, where the help has one.
  def test_what_worries_somebody_says_which_page_is_about_it
    opening = opening()
    opening.open

    assert_equal :cant_open, opening.fault(StandardError.new("oops")).help
    assert_equal %i[copies copies], [opening.before_bringing_back("Bakery"), opening.ask_password("Bakery.age")].map(&:help)
    assert_nil opening.welcome("").help
  end
end
