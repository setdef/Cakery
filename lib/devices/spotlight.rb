# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "log"

Step.framework("CoreSpotlight")
Step.framework("UniformTypeIdentifiers")

module Bakery
  # The system's search on a Mac, an iPhone, or an iPad, by Core Spotlight, for KeepSearch.
  #
  # The index has a name, since only such a one keeps a token, and it is protected so that the
  # system can read none of it while the device is locked. An app that isn't packaged must not make
  # one: whatever it put there would belong to Ruby, and choosing a result would open nothing.
  #
  # A trial is in the search beside the bakery that somebody works with, and mustn't take anything of
  # that out. So it puts its word before each domain and identifier that the system gets, and takes
  # out its bakeries by their domains. Apple doesn't say whether taking everything out of an index
  # with a name of its own leaves what other names put there.
  #
  # The system calls back on other threads, and every block here is called on the main one.
  class Spotlight
    NAME = "Bakery"
    # In seconds, between two portions of the work, so that whoever is at the app has their turn. A
    # timer of this kind waits while somebody scrolls.
    BETWEEN = 0.01
    # How many drawings are remembered, since many cakes look alike.
    DRAWINGS = 100

    # Whether the device indexes anything.
    def self.available? = Step::CSSearchableIndex.indexing_available?
    # A trial has an index of its own.
    def self.index(trial) = Step::CSSearchableIndex.alloc.init_with_name(trial.name(NAME), protection_class: Step::NSFileProtectionComplete)

    # `drawing` gives the PNG of a cake, as NSData, or nil.
    def initialize(index, trial:, &drawing)
      @index = index
      @mark = trial.mark
      @drawing = drawing
      @drawn = {}
      @log = Log.new("search")
      # The index doesn't hold its delegate.
      index.index_delegate = @delegate = Delegate.new(@mark)
    end

    def later(&block)
      Step::NSTimer.scheduled_timer_with_time_interval(BETWEEN, repeats: false) { |_timer| block.call }
    end

    # A result that another word put there is one that isn't here, and has no identifier.
    def own(identifier) = identifier.start_with?(@mark) ? identifier.delete_prefix(@mark) : ""

    # What somebody did with the search, from the NSUserActivity that the system hands the app.
    def read(activity)
      case activity.activity_type.to_s
      when Step::CSSearchableItemActionType.to_s then [:show, said(activity, Step::CSSearchableItemActivityIdentifier)]
      when Step::CSQueryContinuationActionType.to_s then [:search, said(activity, Step::CSSearchQueryString)]
      end
    end

    def when_lost(&block) = @delegate.lost = block

    def token
      @index.fetch_last_client_state_with_completion_handler do |state, error|
        failed("say what it has", error) if error
        soon { yield state && state.length.positive? ? state.bytes.read_bytes(state.length) : nil, error.nil? }
      end
    end

    def change(add, gone, token, &done)
      @index.begin_index_batch
      @index.index_searchable_items(add.map { |identifier, domain, entry| item(marked(identifier), marked(domain), entry) }, completion_handler: nil) unless add.empty?
      @index.delete_searchable_items_with_identifiers(gone.map { |one| marked(one) }, completion_handler: nil) unless gone.empty?
      @index.end_index_batch_with_client_state(Step::NSData.data_with_bytes(token, length: token.bytesize), completion_handler: told("change what it has", &done))
    end

    def drop(domains, &done)
      @index.delete_searchable_items_with_domain_identifiers(domains.map { |one| marked(one) }, completion_handler: told("take a bakery out", &done))
    end

    def clear(domains, &done)
      return drop(domains, &done) unless @mark.empty?

      @index.delete_all_searchable_items_with_completion_handler(told("take everything out", &done))
    end

    private

    def marked(text) = "#{@mark}#{text}"
    def said(activity, key) = activity.user_info.object_for_key(key).to_s

    def soon(&) = Step.on_main_async(&)

    # A completion handler that gives the block whether it was done.
    def told(what)
      lambda do |error|
        failed(what, error) if error
        soon { yield error.nil? }
      end
    end

    def failed(what, error) = @log.error(error.localized_description.to_s, public: "The search refused to #{what}: #{error.domain} #{error.code}.")

    # One that isn't given a time of expiry goes by itself after a while.
    def item(identifier, domain, entry)
      set = Step::CSSearchableItemAttributeSet.alloc.init_with_content_type(Step::UTTypeContent)
      set.title = entry.title
      set.content_description = entry.text
      set.keywords = entry.words
      set.ranking_hint = entry.rank if entry.rank
      entry.cake&.then { |cake| drawn(cake)&.then { |png| set.thumbnail_data = png } }
      item = Step::CSSearchableItem.alloc.init_with_unique_identifier(identifier, domain_identifier: domain, attribute_set: set)
      item.expiration_date = Step::NSDate.distant_future
      item
    end

    def drawn(cake)
      @drawn.clear if @drawn.size >= DRAWINGS
      @drawn[cake] ||= @drawing&.call(cake)
    end

    # Hears that the search wants some of it again.
    class Delegate < Step::NSObject
      adopt :CSSearchableIndexDelegate

      attr_writer :lost

      def initialize(mark)
        super()
        @mark = mark
      end

      # Both methods of the protocol start with searchableIndex:, so in Ruby they are one.
      def searchable_index(_index, reindex_all_searchable_items_with_acknowledgement_handler: nil, reindex_searchable_items_with_identifiers: nil, acknowledgement_handler: nil)
        done = reindex_all_searchable_items_with_acknowledgement_handler || acknowledgement_handler
        identifiers = reindex_searchable_items_with_identifiers&.map(&:to_s)&.filter_map { |one| one.delete_prefix(@mark) if one.start_with?(@mark) }
        Step.on_main_async { @lost ? @lost.call(identifiers, -> { done.call }) : done.call }
      end
    end
  end
end
