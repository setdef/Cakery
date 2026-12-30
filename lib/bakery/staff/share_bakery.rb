# frozen_string_literal: true

require_relative "output"

module Bakery
  # An owner has one bakery on all of their devices. This says how that stands, and what
  # they can do about it. The app shares by itself.
  class ShareBakery
    # Each way that it can stand.
    KINDS = %i[looking arriving catching_up nothing_yet nobody unreachable leaving shared watching ended stuck strange old full disk broken signed_out apart stranger removed].freeze
    URGENT = %i[stuck strange old full disk signed_out apart stranger removed ended].freeze
    # How it stands when what the other devices shared isn't all here, though somebody asked for it,
    # and how it stands when more of it is still to come.
    MISSING = %i[nobody unreachable signed_out apart stranger removed ended disk broken old strange].freeze
    COMING = %i[looking arriving catching_up].freeze

    # How long somebody who opens the app for the first time waits for word from the store, in
    # seconds.
    LONGEST_LOOK = 10
    # `beginning` is a BeginBakery, `flavors` the repository of these, and `permission` answers `may_change?`. `sharing` is a Sharing, or
    # nil where the app can't share.
    def initialize(sharing, beginning:, flavors:, permission:)
      @sharing = sharing
      @beginning = beginning
      @flavors = flavors
      @permission = permission
    end

    # Begins to share. A bakery that is new on this device takes over the one that its owner
    # has elsewhere. The block is called once, when the bakery can be shown: with nil, or where
    # somebody has to choose how to begin, with :new, or :unsure when nobody could tell whether they
    # have a bakery elsewhere.
    def start(&ready)
      @ready = ready
      begun = !@beginning.new?
      # First, since a screen shows how the sharing stands as soon as there is one.
      @sharing&.start { |there| answer(there) }
      return answer(true) if begun

      answer(false) unless @sharing
    end

    # Shares no more, before another takes the place of the bakery.
    def stop
      @ready = nil
      @sharing&.stop
    end

    # Whether somebody is no longer in the bakery of another's that this is, and what they did
    # that never got there.
    def ended? = kind == :ended
    def lost = @sharing&.lost.to_a

    def longest_look = LONGEST_LOOK
    # Waits for the store no longer, once LONGEST_LOOK has gone by.
    def stop_looking = answer(nil)

    # How it stands, by one of KINDS, or nil where the app can't share.
    def kind = @sharing&.standing&.kind
    # Who is in the bakery, each a Sharing::Member by their id, as far as the store has said so.
    def members = @sharing&.standing&.members.to_h

    # Whether the app can share at all.
    def shares? = @sharing ? true : false

    # The News, or nil where the app can't share.
    def news
      standing = @sharing&.standing or return
      news_of(standing.kind, standing)
    end

    # The News that somebody at work should see at once, or nil.
    def headline = news&.then { |news| news if news.urgent || arriving? }

    # Whether all that is new could be read, once a look for it has ended.
    def up_to_date? = kind != :strange
    # Somebody has seen what the news says. News that the app needs an update isn't urgent any more then,
    # and is there for whoever looks how the sharing stands.
    def seen = (@sharing&.seen unless up_to_date?)

    # Whether somebody may only look at the bakery.
    def only_to_look? = !@permission.may_change?

    # Whether the bakery is on its way from the store, so that what is here isn't all of it.
    def arriving? = kind == :arriving

    # The same, or it stopped on the way for now. What is missing here can then still come, and whoever adds
    # it would have it twice.
    def to_come? = @sharing&.standing&.to_come || false

    # Whether something is on its way to the store or from there, which would come later if the app ended
    # now.
    def busy? = %i[looking arriving catching_up leaving].include?(kind)

    # Calls the block when there is other news.
    def watch = @sharing&.watch { |_standing| yield }

    # Does what the button of the news says.
    def go_ahead = @sharing&.go_ahead

    # Looks for what is new. Say so every minute, and `at_once` when somebody comes back to
    # the app or a notification came. The block is called once what is new is here, or the store
    # can't be reached.
    def look_again(at_once: false, &) = @sharing&.look_again(at_once:, &)

    # Looks for what is new, for somebody who asked. The block hears once: nil when what was
    # there is here, or the News of why it isn't. They hear once that the app needs an update. Returns what to call once `longest_look` has gone
    # by, since the store doesn't have to answer.
    def ask_for_news(&heard)
      tell = lambda do |why|
        asked = heard
        heard = nil
        asked&.call(why.call)
      end
      look_again(at_once: true) { tell.call(-> { missing }) }
      -> { tell.call(-> { late }) }
    end

    # Whether what somebody entered since a copy was made comes back after they bring that back.
    def comes_back? = @sharing&.shared? || false

    private

    def news_of(kind, standing) = Output::News.new(kind:, urgent: URGENT.include?(kind) && !standing.seen, orders: standing.orders, waiting: standing.waiting, stuck: standing.stuck, ready: @flavors.all.any?)

    # The News of why what was asked for isn't here, or nil when it is, or they know why.
    def missing
      return if !MISSING.include?(kind) || @sharing&.standing&.seen

      news.tap { seen }
    end

    # Why somebody who waited long enough has nothing: how it stands, where that says it, and
    # otherwise that the store didn't answer.
    def late
      why = COMING.include?(kind) ? news : missing
      why || @sharing&.standing&.then { |standing| news_of(:unreachable, standing) }
    end

    def answer(there)
      ready = @ready or return
      @ready = nil
      # A guest has a bakery to go into, whatever the store says and however long it takes.
      # What a bakery begins with comes along with one that is elsewhere already.
      return ready.call(nil) if there || @sharing&.guest?

      ready.call(there.nil? ? :unsure : :new)
    end
  end
end
