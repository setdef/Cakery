# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "../../bakery/opening/boundary"
require_relative "../coming_back"
require_relative "../long_work"

module Bakery
  # A copy in iCloud Drive, a folder or one file, of which something can have yet to come to this device.
  # Foundation's file coordinator gets that, so nobody waits for it on the thread of the screens. Call
  # `go_on` until there is no more to do.
  class CopyInICloud
    # So many files are asked for together. More would come sooner, and be counted later.
    TOGETHER = 10

    # The state that iCloud has for a path, or nil for what isn't in iCloud, or isn't there.
    STATE = lambda do |path|
      key = Step::NSURLUbiquitousItemDownloadingStatusKey
      Step::NSURL.file_url_with_path(path).resource_values_for_keys([key])&.then { |values| values[key]&.to_s }
    rescue Step::Error
      nil
    end
    COORDINATOR = -> { Step::NSFileCoordinator.alloc.init_with_file_presenter(nil) }

    # One for the copy at a path, or nil when there is nothing to wait for: it isn't in iCloud, or is one
    # file that is here. Whether all of a folder is here takes a look at each file, which is a part of
    # the work.
    def self.at(path, state: STATE, coordinator: COORDINATOR)
      how = state.call(path)
      new(path, state:, coordinator:) if how && (File.directory?(path) || how != Step::NSURLUbiquitousItemDownloadingStatusCurrent.to_s)
    end

    # How many files are here, and how many the copy has, or nil until somebody can say.
    attr_reader :files

    def initialize(path, state:, coordinator:)
      @path = path
      @state = state
      @coordinator = coordinator
      @files = nil
      @work = LongWork.new { |turns| fetch(turns) }
    end

    def go_on = @work.go_on
    def stop = @work.stop

    private

    def fetch(turns)
      get([@path], turns)
      return unless File.directory?(@path)

      # What is in a folder can be listed only once that is here.
      photos = File.join(@path, "Photos")
      get([photos], turns) if Dir.exist?(photos)
      get_files([File.join(@path, Journal::NAME), *ComingBack.photos_in(@path).map { |name| File.join(photos, name) }], turns)
    end

    def get_files(paths, turns)
      here = 0
      missing = paths.reject do |path|
        @files = [here, paths.size]
        turns.reached(0)
        here?(path).tap { |there| here += 1 if there }
      end
      @files = [here, paths.size]
      missing.each_slice(TOGETHER) do |some|
        get(some, turns)
        @files = [here += some.size, paths.size]
      end
    end

    # A file that is there in an older version counts as one that has yet to come.
    def here?(path) = [nil, Step::NSURLUbiquitousItemDownloadingStatusCurrent.to_s].include?(@state.call(path))

    def get(paths, turns)
      paths = paths.reject { |path| here?(path) }
      return if paths.empty?

      # iOS cancels the wait of an app that it suspends, and nobody stopped that.
      nil while wait_for(paths, turns) == :canceled
    end

    # Raises a CannotOpen when the system says that one can't come.
    def wait_for(paths, turns)
      answers = Queue.new
      waits = true
      coordinator = @coordinator.call
      intents = paths.map { |path| Step::NSFileAccessIntent.reading_intent_with_url(Step::NSURL.file_url_with_path(path), options: Step::NSFileCoordinatorReadingWithoutChanges) }
      # The answer comes on a thread of the queue's, and does nothing there but say so.
      coordinator.coordinate_access_with_intents(intents, queue: Step::NSOperationQueue.new) { |error| answers << [error&.code, error&.localized_description&.to_s] }
      turns.wait while answers.empty?
      waits = false
      code, why = answers.pop
      return :canceled if code == Step::NSUserCancelledError
      raise CannotOpen.new(:not_brought, why) if code
    ensure
      # Somebody stopped the work. This returns at once, whatever the coordinator waits for.
      coordinator&.cancel if waits
    end
  end
end
