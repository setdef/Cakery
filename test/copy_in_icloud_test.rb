# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# A copy in iCloud Drive that has yet to come to the device. What asks iCloud for it stands in here, so
# that no test reaches an account, and answers when a test says so.
require "minitest/autorun"
require "tmpdir"
require_relative "../lib/main/core"
require_relative "../lib/storage/icloud/copy_in_icloud"
require_relative "nothing_unheard"

class CopyInICloudTest < Minitest::Test
  CopyInICloud = Bakery::CopyInICloud
  CURRENT = Step::NSURLUbiquitousItemDownloadingStatusCurrent.to_s
  MISSING = Step::NSURLUbiquitousItemDownloadingStatusNotDownloaded.to_s

  # Has what was asked for, by path, and who has yet to hear of it.
  class Coordinator
    attr_reader :asked, :canceled

    def initialize
      @asked = []
      @canceled = 0
    end

    def coordinate_access_with_intents(intents, queue:, &answer)
      raise ArgumentError, "the screens would wait" if queue == Step::NSOperationQueue.main_queue

      @asked << intents.map { |intent| intent.url.path.to_s }
      @answer = answer
    end

    # As Foundation does, on another thread.
    def answer(error = nil) = Thread.new { @answer.call(error) }.join
    def cancel = @canceled += 1
  end

  def setup
    @place = File.realpath(Dir.mktmpdir)
    @coordinator = Coordinator.new
    @states = Hash.new(CURRENT)
  end

  def teardown = FileUtils.remove_entry(@place)

  def at(path) = CopyInICloud.at(path, state: @states.method(:[]), coordinator: -> { @coordinator })
  def in_place(name, bytes = "x") = File.join(@place, name).tap { |path| FileUtils.mkdir_p(File.dirname(path)) && File.write(path, bytes) }

  # A folder with a journal and so many photos, of which these have yet to come.
  def folder(photos, missing)
    in_place("Copy/#{Bakery::Journal::NAME}")
    all = Array.new(photos) { |at| in_place("Copy/Photos/#{Bakery::Photos.name(at.to_s)}") }
    all.first(missing).each { |path| @states[path] = MISSING }
    [File.join(@place, "Copy"), all.first(missing)]
  end

  # Says that what was asked for is here, and goes on until something else is asked for, or all is here.
  def bring(work)
    count = @coordinator.asked.size
    @coordinator.asked.last.each { |path| @states[path] = CURRENT }
    @coordinator.answer
    nil while work.go_on && @coordinator.asked.size == count
  end

  def test_nobody_waits_for_a_copy_that_is_here
    file = in_place("Copy.age")

    assert_nil at(file)
    @states[file] = nil

    assert_nil at(file)
    assert_nil CopyInICloud.at(file)
    assert_nil CopyInICloud.at(@place)
    assert_nil CopyInICloud.at(File.join(@place, "Nothing"))
  end

  def test_one_file_comes
    file = in_place("Copy.age")
    @states[file] = MISSING
    work = at(file)
    3.times { assert work.go_on }

    assert_equal [[[file]], nil], [@coordinator.asked, work.files]
    @coordinator.answer

    refute work.go_on
    assert_equal 0, @coordinator.canceled
  end

  def test_a_folder_says_how_many_of_its_files_are_here_and_asks_for_the_others_alone
    path, missing = folder(20, 13)
    work = at(path)
    nil while work.go_on && @coordinator.asked.empty?

    assert_equal [8, 21], work.files
    bring(work)

    assert_equal [18, 21], work.files
    bring(work)

    assert_equal [21, 21], work.files
    refute work.go_on
    assert_equal missing.sort, @coordinator.asked.flatten.sort
  end

  # Nobody can list what is in a folder that has yet to come.
  def test_a_folder_comes_before_what_is_in_it
    path, = folder(1, 0)
    @states[path] = @states[File.join(path, "Photos")] = MISSING
    work = at(path)
    2.times { bring(work) }

    assert_equal [[path], [File.join(path, "Photos")]], @coordinator.asked
    assert_equal [2, 2], work.files
  end

  def test_whoever_stops_waits_for_nothing_and_a_late_answer_does_nothing
    file = in_place("Copy.age")
    @states[file] = MISSING
    work = at(file)
    work.go_on
    work.stop

    assert_equal [1, false], [@coordinator.canceled, work.go_on]
    @coordinator.answer

    refute work.go_on
    assert_equal 1, @coordinator.asked.size
  end

  def error(code, words) = Step::NSError.error_with_domain(Step::NSCocoaErrorDomain, code:, user_info: { Step::NSLocalizedDescriptionKey => words })

  def test_somebody_hears_why_a_copy_can_not_come
    file = in_place("Copy.age")
    @states[file] = MISSING
    work = at(file)
    @coordinator.answer(error(Step::NSUbiquitousFileUbiquityServerNotAvailable, "There is no network."))

    assert_equal [:not_brought, "There is no network."], assert_raises(Bakery::CannotOpen) { work.go_on }.then { |error| [error.reason, error.detail] }
  end

  # iOS cancels the wait as it suspends an app.
  def test_a_wait_that_the_system_cancels_begins_again
    file = in_place("Copy.age")
    @states[file] = MISSING
    work = at(file)
    @coordinator.answer(error(Step::NSUserCancelledError, "Canceled"))

    assert work.go_on
    assert_equal [[file], [file]], @coordinator.asked
    bring(work)

    refute work.go_on
  end

  # Foundation itself, with a file that is here and that this calls missing.
  def test_foundation_answers
    file = in_place("Copy.age")
    work = CopyInICloud.at(file, state: ->(_path) { MISSING })
    ends = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 60
    sleep 0.005 while (more = work.go_on) && Process.clock_gettime(Process::CLOCK_MONOTONIC) < ends

    refute more
  ensure
    work&.stop
  end
end
