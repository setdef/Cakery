# frozen_string_literal: true

# A copy of the bakery in one file, which a password locks: what it has, what it tells others, and
# what is left of it when somebody stops or the app ends.
require "minitest/autorun"
require "open3"
require "rbconfig"
require "rubygems/package"
require "tmpdir"
require_relative "forgotten"
require_relative "fake_history"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

class LockedCopyTest < Minitest::Test
  Folder = Bakery::Folder
  LockedCopy = Bakery::LockedCopy
  PASSWORD = "tart"

  def setup
    @place = Dir.mktmpdir
    @home = File.join(@place, "Bakery")
    @copy = File.join(@place, "Copy.age")
    @history = FakeHistory.new
    open_again
  end

  def teardown
    @folder&.close
    FileUtils.remove_entry(@place)
  end

  def close
    @folder&.close
    @folder = nil
  end

  def open_again
    close
    @folder = Folder.new(@home)
    @records = @folder.records
    BakeryParts.beginning(@records).call if BakeryParts.beginning(@records).new?
  end

  def edit(id) = OrderParts::OneOrder.new(@records, id, history: @history)
  def take_order(name) = edit(OrderParts.take(@records, history: @history).call(customer: Bakery::Customer.new(name:), allergy_free: true))
  def names = @records.orders.all.map { |order| order.customer.name }.sort
  def everything_in(folder) = Dir.glob("**/*", base: folder).map { |name| [name, File.join(folder, name)] }.select { |_, path| File.file?(path) }.sort.to_h { |name, path| [name, File.binread(path)] }

  def finish(work)
    nil while work.go_on
    work.result
  end

  # A guess needn't take long where nobody guesses.
  def locking(password = PASSWORD) = @folder.lock_copy(@copy, password, factor: 4)
  def lock(password = PASSWORD) = finish(locking(password))
  def plain_copy = File.join(@place, "Plain").tap { |path| finish(@folder.copy_to(path)) }

  # Brings it back into the bakery's folder, whose bakery stays open until then.
  def coming(password = PASSWORD) = Folder.bring_back(@copy, @home, password) { close }
  def on_its_way = File.join(@home, Bakery::ComingBack::FOLDER)

  def bring_back(password = PASSWORD)
    finish(coming(password))

    refute Dir.exist?(on_its_way)
    open_again
  end

  def test_a_locked_copy_brings_everything_back
    order = take_order("Ansel Birch")
    order.add_photo("a picture")
    lock
    take_order("Too Late")
    bring_back

    assert_equal [["Ansel Birch"], "a picture"], [names, edit(order.id).photo]
  end

  # Whoever waits for years of photos waits for each to be written once.
  def test_the_photos_of_an_unlocked_copy_move_into_the_bakery
    take_order("Ansel Birch").add_photo("a picture")
    lock
    @home = File.join(@place, "New")
    work = coming
    nil until Dir[File.join(on_its_way, "Photos", "*")].any? || !work.go_on(0)
    written = File.stat(Dir[File.join(on_its_way, "Photos", "*")].first).ino
    finish(work)

    assert_equal written, File.stat(Dir[File.join(@home, "Photos", "*")].first).ino
  end

  def test_what_is_done_never_goes_back
    work = Bakery::LongWork.new { |turns| [0.5, 0.3, 2].each { |done| turns.reached(done) } }
    far = [work.done]
    far << work.done while work.go_on(0)

    assert_equal [0.5, 0.5, 1.0], far
  end

  def test_it_comes_back_on_a_device_that_has_nothing
    order = take_order("Ansel Birch")
    order.add_photo("a picture")
    lock
    @home = File.join(@place, "New")
    bring_back

    assert_equal [["Ansel Birch"], "a picture"], [names, edit(order.id).photo]
  end

  # What comes of `age -d Copy.age | tar x`, by which an owner opens it without the app.
  def test_what_is_in_it_is_an_ordinary_copy
    take_order("Ansel Birch").add_photo("a picture")
    plain = plain_copy
    lock
    out = File.join(@place, "Out")
    FileUtils.mkdir_p(out)
    tar = File.open(@copy, "rb") { |file| Bakery::Age.open(file, PASSWORD).read }
    said, status = Open3.capture2e("tar", "xf", "-", "-C", out, stdin_data: tar, binmode: true)

    assert_predicate status, :success?, said
    assert_equal everything_in(plain), everything_in(File.join(out, LockedCopy::FOLDER))
  end

  def test_nobody_learns_anything_by_looking_at_it
    lock
    empty = File.size(@copy)
    20.times { |at| take_order("Ansel Birch #{at}") }
    take_order("Wren Vale").add_photo("a picture")
    lock
    file = File.binread(@copy)

    ["Birch", "Vale", "a picture", "jsonl", "Photos", Bakery::Photos.name("a picture")].each { |words| refute_includes file, words }
    assert_equal empty, file.bytesize
  end

  def test_its_size_goes_by_steps
    megabyte = 1 << 20

    assert_equal([1, 1, 2, 4, 64, 128, 192], [0, 1, 1.01, 3, 64, 64.01, 129].map { |size| LockedCopy.step((size * megabyte).to_i) / megabyte })
  end

  def test_it_has_the_bakery_as_it_was_when_somebody_chose_it
    take_order("Ansel Birch").add_photo("a picture")
    forgotten = take_order("Wren Vale")
    work = locking
    take_order("Too Late")
    Forgotten.call(@records, @folder, forgotten.order.customer.id)
    take_order("Later Still")
    finish(work)
    @home = File.join(@place, "New")
    bring_back

    assert_equal ["Ansel Birch", "Wren Vale"], names
  end

  def test_a_wrong_password_changes_nothing
    take_order("Ansel Birch")
    lock
    before = everything_in(@place)

    assert_raises(Bakery::WrongPassword) { finish(coming("tarts")) }
    assert_equal before, everything_in(@place)
  end

  # An é is one letter from one keyboard, and an e with an accent after it from another.
  def test_a_password_is_the_same_from_every_keyboard
    take_order("Ansel Birch")
    lock("cr\u00E8me br\u00FBl\u00E9e")
    bring_back("cre\u0300me bru\u0302le\u0301e")

    assert_equal ["Ansel Birch"], names
  end

  def test_a_copy_that_was_cut_or_changed_is_refused_and_leaves_nothing
    take_order("Ansel Birch").add_photo("a picture")
    lock
    whole = File.binread(@copy)
    before = everything_in(@home)
    changed = whole.dup.tap { |file| file.setbyte(-100, file.getbyte(-100).to_i ^ 1) }
    [whole.byteslice(0, whole.size / 2), whole.byteslice(0, whole.size - 1), "#{whole}x", changed].each do |file|
      File.binwrite(@copy, file)

      assert_raises(Bakery::Age::Broken) { finish(coming) }
      assert_equal before, everything_in(@home)
    end
  end

  # Anybody can send a file and its password.
  def test_a_file_with_something_else_in_it_is_refused_and_writes_nowhere
    archives = ["notes.txt", "../#{Folder::ASIDE}/x", "Photos/#{'a' * 64}"].map { |name| ->(out) { Gem::Package::TarWriter.new(out) { |tar| tar.add_file_simple(name, 0o600, 5) { |file| file.write("words") } } } }
    longer = ->(out) { out.write(Gem::Package::TarHeader.new(name: Bakery::Journal::NAME, mode: 0o600, size: 9000, prefix: "").to_s) }
    [*archives, longer, ->(out) { out.write("words " * 500) }, ->(out) { out.write("") }].each do |contents|
      File.open(@copy, "wb") { |file| Bakery::Age.lock(file, PASSWORD, factor: 2, &contents) }
      before = everything_in(@place)

      assert_equal :no_copy_in_file, assert_raises(Bakery::CannotOpen) { finish(coming) }.reason
      assert_equal before, everything_in(@place)
    end
  end

  # Another program can name a file in any bytes, and a drive can take two names for one that differ
  # only in their capitals.
  def test_what_has_no_place_in_a_copy_is_passed_over_whatever_it_is_called
    take_order("Ansel Birch")
    names = ["#{"\xFF".b}notes", "Bakery/Photos/#{'A' * 64}", "Bakery/#{Bakery::Journal::NAME}"]
    archive = names.map { |name| header(name, 3) + "abc".ljust(512, "\0") }.join
    File.open(@copy, "wb") { |file| Bakery::Age.lock(file, PASSWORD, factor: 2) { |out| out.write(archive) } }

    out = File.join(@place, "Out")
    finish(Bakery::LongWork.new { |turns| LockedCopy.unlock(@copy, PASSWORD, out, turns) })

    assert_equal [Bakery::Journal::NAME], everything_in(out).keys
  end

  # The first lines of a file in an archive. RubyGems writes no name that isn't text.
  def header(name, size)
    letters = "x" * name.bytesize
    text = Gem::Package::TarHeader.new(name: letters, mode: 0o600, size:, prefix: "").to_s.b.sub(letters, name.b)
    text[148, 8] = " " * 8
    text[148, 8] = format("%06o\0 ", text.sum(0))
    text
  end

  # A locked file can have a film in it, and not a bakery. Somebody can stop that too.
  def test_somebody_gets_their_turn_while_a_large_file_is_passed_over
    pieces = 20
    File.open(@copy, "wb") do |file|
      Bakery::Age.lock(file, PASSWORD, factor: 2) { |out| out.write(header("film", pieces * LockedCopy::PIECE) + ("\0" * (pieces * LockedCopy::PIECE))) }
    end
    work = coming
    turns = Set[]
    assert_raises(Bakery::CannotOpen) { turns << work.done while work.go_on(0) }

    assert_operator turns.size, :>=, pieces
  end

  def test_it_says_how_far_it_is
    take_order("Ansel Birch").add_photo("picture " * 100_000)
    [-> { locking }, -> { coming }].each do |begun|
      work = begun.call
      far = [work.done]
      far << work.done while work.go_on(0)

      assert_equal [0.0, 1.0], [far.first, work.done]
      assert_equal far.sort, far
      assert_operator far.uniq.size, :>, 3
    end
  end

  def test_whoever_stops_leaves_nothing_half_done
    take_order("Ansel Birch").add_photo("picture " * 100_000)
    lock
    [-> { locking }, -> { coming }].each do |begun|
      before = everything_in(@place)
      [0.0, 0.01, 0.9].each do |far|
        work = begun.call
        nil while work.done < far && work.go_on(0)

        assert_operator work.done, :>=, far
        work.stop

        refute work.go_on
        assert_equal before, everything_in(@place)
      end
    end
  end

  def test_a_copy_that_can_not_be_made_or_opened_says_so
    File.write(File.join(@place, "file"), "")
    @copy = File.join(@place, "file", "Copy.age")

    assert_equal :no_copy_made, assert_raises(Bakery::NotKept) { lock }.reason
    assert_equal :copy_not_opened, assert_raises(Bakery::CannotOpen) { finish(coming) }.reason
  end

  # Another Ruby is ended while what was in the copy is there unlocked.
  def end_while_unlocked
    take_order("Ansel Birch").add_photo("picture " * 100_000)
    lock
    script = "require ARGV[0]; work = Bakery::Folder.bring_back(*ARGV[1..]); work.go_on(0) until Dir[File.join(ARGV[2], Bakery::ComingBack::FOLDER, 'Photos', '*')].any?; puts; $stdout.flush; sleep"
    Open3.popen2(RbConfig.ruby, "-e", script, File.expand_path("../lib/main/core", __dir__), @copy, @home, PASSWORD) do |_, out, program|
      out.gets
      Process.kill(:KILL, program.pid)
    end

    assert Dir.exist?(on_its_way)
  end

  def test_the_end_of_the_program_leaves_nothing_unlocked
    end_while_unlocked
    open_again

    refute Dir.exist?(on_its_way)
    assert_equal ["Ansel Birch"], names
  end

  # A slow drive can take long to write what it was given.
  def test_nobody_waits_for_the_drive
    take_order("Ansel Birch").add_photo("a picture")
    waited = []
    watch = Module.new { define_method(:sync) { |file| (waited << [File.basename(file.path), Thread.current == Thread.main]) && super(file) } }
    Bakery::Journal.singleton_class.prepend(watch)
    lock
    watch.send(:remove_method, :sync)
    file = waited.select { |name, _| name.start_with?("Copy.age") }

    assert_equal [["Copy.age.new", false]], file
  end

  def test_whoever_stops_does_not_wait_for_the_drive_either
    begun = Queue.new
    written = Queue.new
    work = Bakery::LongWork.new { |turns| turns.elsewhere { (begun << true) && written.pop } }
    begun.pop
    work.stop

    refute work.go_on
    written << true
  end

  # The program from a clone can be started twice. The second finds the journal locked, and quits.
  def test_another_copy_of_the_app_leaves_what_this_one_is_bringing_back
    take_order("Ansel Birch").add_photo("picture " * 100_000)
    lock
    take_order("Too Late")
    work = coming
    nil until Dir[File.join(on_its_way, "Photos", "*")].any? || !work.go_on(0)

    assert_raises(Bakery::InUse) { Folder.new(@home) }
    finish(work)
    open_again

    assert_equal ["Ansel Birch"], names
  end

  def test_a_damaged_bakery_keeps_nothing_unlocked_either
    end_while_unlocked
    close
    File.write(File.join(@home, Bakery::Journal::NAME), "?\n", mode: "a")

    assert_raises(Bakery::Damaged) { Folder.new(@home) }
    refute Dir.exist?(on_its_way)
  end

  # What a Ruby says that began without RubyGems: whether it can lock a copy, whether it can judge a
  # password, and whether a copy comes back that it locked. With `gone`, it has none of RubyGems' files.
  def without_rubygems(gone)
    script = <<~RUBY
      require "rbconfig"
      real = RbConfig::CONFIG["rubylibdir"]
      if ARGV[2] == "true"
        Dir.each_child(real) { |name| File.symlink(File.join(real, name), File.join(ARGV[1], name)) unless name.start_with?("rubygems") }
        $LOAD_PATH.map! { |path| path == real ? ARGV[1] : path }
      end
      require ARGV[0]
      home, copy, other = %w[Home Copy.age Other].map { |name| File.join(ARGV[1], name) }
      possible = Bakery::LockedCopy.possible?
      puts possible, Bakery::JudgePassword.possible?
      exit unless possible
      folder = Bakery::Folder.new(home)
      BakeryParts.beginning(folder.records).call
      [folder.lock_copy(copy, "tart", factor: 4), Bakery::Folder.bring_back(copy, other, "tart")].each { |work| nil while work.go_on }
      puts Bakery::Folder.new(other).records.flavors.all.size
    RUBY
    Dir.mktmpdir do |place|
      Open3.capture2e({ "RUBYOPT" => nil, "BUNDLER_SETUP" => nil }, RbConfig.ruby, "--disable-gems", "-e", script, File.expand_path("bakery_parts", __dir__), place, gone.to_s).first.split
    end
  end

  def test_a_ruby_that_lacks_rubygems_says_that_it_can_not_lock_a_copy
    assert_equal %w[false false], without_rubygems(true)
  end

  def test_a_ruby_that_began_without_rubygems_locks_a_copy_and_opens_it
    assert_equal ["true", "false", @records.flavors.all.size.to_s], without_rubygems(false)
  end

  def test_the_two_kinds_of_copy_can_be_told_apart
    lock
    plain = plain_copy

    assert_equal([true, false, false], [@copy, plain, File.join(plain, Bakery::Journal::NAME)].map { |path| LockedCopy.here?(path) })
  end
end
