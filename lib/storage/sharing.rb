# frozen_string_literal: true

require_relative "folder"
require_relative "ledger"
require_relative "outbox"

module Bakery
  # Decides what this device shares with the owner's others, when, and what becomes of what
  # they shared. Nobody sets this up or ends it: it goes on for as long as the app runs.
  #
  # `cloud` is a way to share, such as iCloud. It answers `look`, `open`, `close`, `make`,
  # `fetch`, `offer`, `answer`, and `soon`, and says what became of them with the messages
  # from `signed_in` to `failed`. A bakery can be somebody else's (Folder#membership). Then
  # whoever has this device is a guest there: they share what they do as its owner does, unless
  # they may only look, and what they have of it ends once they are taken out. All of it happens on one thread. `prepare` is
  # called before changes leave, for whoever has to change something first, and `named` with what
  # people are called, by their ids.
  class Sharing
    # What a cloud finds before anything is shared: the `owner`, whose account it is; whether
    # there is a `bakery`, or there was one that is `deleted`; whether it has any of the changes
    # that it was asked for; and the text of its `mark`, or nil. `may_change` is false for a
    # guest who may only look.
    Found = Data.define(:owner, :bakery, :deleted, :ours, :mark, :may_change)

    class Found
      def initialize(owner:, bakery:, deleted:, ours:, mark:, may_change: true) = super
    end

    # Something that a guest did and that never got into the bakery: what they would call it, and
    # when they did it.
    Lost = Data.define(:act, :at)
    # Somebody who is in the bakery: what the cloud calls them, or an empty name, and whether they
    # may change it or only look.
    Member = Data.define(:name, :may_change)
    # How it stands, for a screen. `kind` is a key of ShareBakery::KINDS. `waiting` is how many
    # changes and photos have yet to leave, `stuck` how many can't, and `orders` how many
    # there are so far while the bakery arrives. `to_come` is whether iCloud has a bakery that isn't all here
    # and is on its way. `seen` is whether somebody has heard already that not all
    # that arrives can be read. `members` has who is in it, by the ids that their
    # changes have, as the cloud said last, also before the app was opened. Their names are in the book.
    Standing = Data.define(:kind, :waiting, :stuck, :orders, :members, :seen, :to_come)

    class Standing
      def initialize(kind:, waiting:, stuck:, orders:, members: {}, seen: false, to_come: false) = super
    end

    # How many changes to read before the screens get their turn.
    SLICE = 500
    # How many things the cloud has at once.
    OFFER = 1000
    # How long to wait before trying again what failed for a reason that can pass, in seconds.
    PATIENCE = 300
    # iCloud takes no more than a megabyte for one change.
    LONGEST = 900_000

    def initialize(folder, cloud, prepare: -> {}, named: ->(_names) {}, clock: -> { Time.now })
      @folder = folder
      @cloud = cloud
      @prepare = prepare
      @named = named
      @lost = []
      @clock = clock
      @watchers = []
      @waiting = []
      @tried_at = clock.call
      cloud.sharing = self
      folder.book.watch { |changes| heard(changes) }
      folder.records.bell.watch { |_what| pass_on if @heard && !@arriving }
    end

    # Calls the block when it stands otherwise.
    def watch(&block) = @watchers << block

    # What a guest did that never got into the bakery, since the last time that somebody asked.
    def lost = @lost.shift(@lost.size)

    # Begins, or goes on from where it was. The block hears once whether iCloud has a bakery
    # of this owner's: true, false, or nil when nobody can tell now.
    def start(&answer)
      @stopped = false
      @answer = answer
      read_again
    end

    # Whether the bakery is another's, who let whoever has this device in.
    def guest? = !@folder.membership.nil?

    # Whether the bakery is in the owner's iCloud.
    def shared? = !@ledger["owner"].nil?

    # Ends it, before something else takes the place of the bakery's file. What the cloud was
    # asked can still be answered after that, and then nobody hears it. A screen that is still there
    # can ask for news, too, when the bakery's files are gone.
    def stop
      @stopped = true
      @unread = nil
      @looking = false
      close
    end

    def standing
      now = kind
      Standing.new(kind: now, waiting: @outbox.size - @stuck.size, stuck: @stuck.size, orders: now == :arriving ? @folder.records.orders.how_many : 0, members: @members || {}, seen: seen?, to_come: to_come?(now))
    end

    # Somebody has heard that not all that arrives can be read. What can't comes again at each start of the
    # app until it is updated, and they needn't hear of it as often.
    def seen
      note("seen" => "yes") unless seen?
      tell
    end

    # Fetches what is new, and tries again what can work by now. An app says it every minute,
    # and with `at_once` when somebody comes back to it or iCloud has news. The block is called
    # once, when what is new is here, or when it isn't going to come for now.
    def look_again(at_once: false, &done)
      return done&.call if @stopped

      @waiting << done if done
      go_after_what_is_new(at_once) unless @unread
      answer_waiting unless @open || @looking || @unread
    end

    # Does what the news has a button for, once the owner chose it: makes one of the
    # bakeries here and in iCloud, or shares the one here anew, with whoever is signed in.
    def go_ahead
      apart = @apart and return join(apart)

      @stranger = false
      begin_anew
    end

    # Whose account it is, or nil when nobody is signed in.
    def signed_in(owner)
      @signed_out = owner.nil?
      @offered = {}
      return turn_away if owner && owner != @ledger["owner"]

      offer
      tell
    end

    # Takes in what other devices shared, and the names of photos that are `gone`. `strange`
    # is whether there was something that the cloud could make nothing of.
    def arrived(parcels, gone: [], strange: false)
      return unless @open

      @arriving = true
      marks, parcels = parcels.partition { |parcel| parcel.name == Outbox::MARK }
      return begin_anew if @outbox.about? && marks.any? { |mark| !@outbox.about?(mark.content) }

      settle(marks.to_h { |mark| [mark.name, mark.content] })
      changes, photos = parcels.partition { |parcel| parcel.kind == :change }
      read = changes.filter_map { |parcel| change(parcel.content) }
      senseless = @folder.receive(read)
      @strange ||= strange || read.size < changes.size || senseless.any?
      photos.each { |parcel| @folder.receive_photo(parcel.name, File.binread(parcel.content)) }
      @outbox.settle({ **changes.to_h { |parcel| [parcel.name, parcel.content] }, **photos.to_h { |parcel| [parcel.name, Outbox::THERE] }, **gone.to_h { |name| [name, Outbox::GONE] } })
      @arriving = false
      pass_on
    rescue NotKept, SystemCallError => e
      fail_for(e)
    ensure
      @arriving = false
    end

    # Whether whoever has this device may change the bakery. What a guest did before they heard
    # that they may only look is lost, and nobody else ever sees it.
    def allowed(may_change)
      return unless guest?

      lose unless may_change
      @folder.allow(may_change)
      tell
    rescue NotKept, SystemCallError => e
      fail_for(e)
    end

    # Who is in the bakery, each a Member by the id that their changes have. An owner who shares it
    # with nobody has none.
    def shared_with(members)
      remember(members)
      @named.call(members.transform_values(&:name))
      tell
    end

    # Whether iCloud answered when it was asked for what is new.
    def reached(there)
      @unreachable = !there
      tell
      answer_waiting
    end

    # All that there was has arrived.
    def fetched
      return unless @open

      @whole = true
      # A bakery that is here but for what can't be read isn't on its way at the next start.
      now = @strange ? "here" : "whole"
      note(now => "yes") unless @ledger[now]
      note("seen" => "no") if seen? && !@strange
      offer
      tell
    end

    # How far the cloud has got, as bytes. They are kept only while all that came before is:
    # the cloud never brings that again to whoever has them.
    def place(bytes)
      @ledger.place = bytes if @open && !@strange
    rescue SystemCallError => e
      fail_for(e)
    end

    # What to send under a name, or nil when nothing can go under it.
    def parcel(name)
      found = @outbox[name] or return
      return found unless found.kind == :change && found.content.bytesize > LONGEST

      refused(name, :never)
      nil
    end

    # There is a place for the bakery in iCloud.
    def made
      note("made" => "yes")
      offer
    end

    # What iCloud has now, by name: the text of a change or of the mark, Outbox::THERE, or Outbox::GONE.
    def sent(found)
      found.each_key { |name| @offered.delete(name) }
      @fault = nil if @fault == :full
      @unreachable = false
      settle(found)
      offer if @offered.size < OFFER / 2
      tell
    end

    # Something didn't leave. `why` is :taken, with `theirs`, what iCloud has under that name;
    # :full, when the owner has no room there; :old, when it takes a later version of the
    # app; :nowhere, when iCloud has no place for the bakery; :forbidden, when a guest may only
    # look; :never; or :later.
    def refused(name, why, theirs = nil)
      return unless @open

      @offered.delete(name)
      case why
      when :taken then taken(name, theirs)
      when :nowhere then @ledger["made"] || guest? ? removed : @cloud.make
      when :forbidden then allowed(false)
      when :full, :old then @fault = why
      when :never then @stuck[name] = true
      end
      tell
    end

    # Somebody deleted the bakery from iCloud. It stays here, and goes there again only when
    # the owner says so. iCloud also tells whoever is new of what was deleted long ago. For a
    # guest it is over: they were taken out, or the bakery is no more.
    def removed
      return if !@ledger["made"] || @ledger["removed"]

      @lost.concat(unsent) if guest?
      # Who was in it is gone with it, and nothing else says so.
      remember({})
      note("removed" => "yes")
      stand_still
    end

    # Something happened that nobody foresaw. Whatever it interrupted happens again.
    def failed(error) = fail_for(error)

    private

    def go_after_what_is_new(at_once)
      return look unless @open || @fault

      @cloud.fetch if @open
      return if !at_once && @clock.call - @tried_at < PATIENCE

      @tried_at = @clock.call
      return read_again unless @open

      @fault = nil
      @offered = {}
      offer
      tell
    end

    def seen? = @ledger["seen"] == "yes"

    def tell
      now = standing
      return if now == @told

      @told = now
      @watchers.each { |watcher| watcher.call(now) }
    end

    # The first that is so counts.
    def kind
      return guest? ? :ended : :removed if @ledger["removed"]
      return :stranger if @stranger
      return :apart if @apart
      # A full iCloud says nothing of what arrives, so one that is out of reach comes first.
      fault = @fault and return (fault == :full && @unreachable ? :unreachable : fault)
      return shared? ? :signed_out : :nobody if @signed_out
      return :unreachable if @unreachable

      shared? ? kind_of_sharing : kind_before_sharing
    end

    # By how it stands. What stops it for now, such as a device without a network, holds back only what comes
    # all the same. A bakery that iCloud says is gone, or that nobody is signed in for, isn't on its way.
    def to_come?(now)
      return false if @whole
      return now != :ended if guest?

      now == :looking || (shared? && %i[arriving catching_up unreachable disk broken old].include?(now))
    end

    # A guest's bakery is there, also when iCloud has yet to show it to them.
    def kind_before_sharing = @unread || @looking || guest? ? :looking : :nothing_yet

    def kind_of_sharing
      return @ledger["here"] ? :catching_up : :arriving unless @whole
      return :strange if @strange
      return :watching unless @folder.book.may_change
      return :leaving if @outbox.size > @stuck.size

      @stuck.empty? ? :shared : :stuck
    end

    # What a guest did that iCloud has yet to get.
    def unsent
      ids = @outbox.changes
      @folder.book.changes.select { |change| ids.include?(change.id) && !change.beginning? }.map { |change| Lost.new(change.act, change.at) }
    end

    # Takes what a guest did that iCloud has yet to get out of the bakery again.
    def lose
      return if @outbox.changes.empty?

      # What the app itself wrote for somebody who may only look is no loss of theirs.
      @lost.concat(unsent) if @folder.book.may_change
      @folder.leave_out(@outbox.changes)
      read_again
    end

    # Reads the whole journal, for what has yet to leave.
    def read_again
      @ledger = Ledger.new(@folder.path)
      @members ||= last_known
      @outbox = Outbox.new(@folder, @ledger)
      @offered = {}
      @stuck = {}
      @fault = @apart = nil
      # The cloud goes on from where it is while it is open, and brings nothing again.
      @strange, @whole = false, !@ledger["whole"].nil? unless @open
      read_on(@unread = @folder.book.changes.each_entry)
    end

    # What somebody does meanwhile goes to the journal's end, and is read there.
    def read_on(changes)
      return unless changes.equal?(@unread)

      SLICE.times { @outbox.take(changes.next) }
      @cloud.soon { read_on(changes) }
    rescue StopIteration
      @unread = nil
      look unless @open
      pass_on
    end

    # The journal has more changes.
    def heard(changes)
      return unless @outbox
      # What waits can have the words that somebody forgot.
      return read_again if changes.any? { |change| Forgetting.in(change).any? }
      return if @unread

      changes.each { |change| @outbox.take(change) }
      @heard = true
    end

    def pass_on
      @heard = false
      @prepare.call
      look if !shared? && @outbox.entered.any?
      offer
      tell
    end

    # Finds out whose iCloud it is, and what it has, before anything goes there or comes.
    def look
      return if @looking || @apart || @unread

      @looking = true
      tell
      @cloud.look(@outbox.entered) do |found|
        next unless @looking

        @looking = false
        @signed_out = found == :signed_out
        @unreachable = found == :unreachable
        found.is_a?(Found) ? decide(found) : answer(@signed_out ? false : nil)
        tell
        answer_waiting unless @open
      end
    end

    # Those who asked for what is new.
    def answer_waiting = @waiting.shift(@waiting.size).each(&:call)

    def answer(there)
      asked = @answer
      @answer = nil
      asked&.call(there)
    end

    # Two bakeries that began apart become one only when their owner says so, since nothing
    # takes them apart again. One where nobody entered anything has nothing to mix.
    def decide(found)
      return go_on(found) if shared?
      return (join(found) if found.bakery) if guest?
      return @apart = found if found.bakery && !found.ours && @outbox.entered.any?

      join(found) if found.bakery || @outbox.entered.any?
    ensure
      answer(found.bakery || guest?)
    end

    # The bakery in iCloud can be another than the one that the ledger is about, though nobody
    # noticed: it was deleted and shared again, or this app is signed for another of
    # CloudKit's environments. Whatever the ledger has counts for nothing then. One that was
    # deleted is there again once the owner shared it from another device.
    def go_on(found)
      return turn_away unless found.owner == @ledger["owner"]
      return (begin_anew if found.bakery && !guest?) if @ledger["removed"]
      return removed if (found.deleted || (guest? && !found.bakery)) && @ledger["made"]

      allowed(found.may_change)

      found.mark && @outbox.about?(found.mark) ? open : begin_anew
    end

    def begin_anew
      @members = {}
      close
      Ledger.forget(@folder.path)
      read_again
    end

    def join(found)
      @apart = nil
      note("owner" => found.owner, (found.bakery ? "made" : "whole") => "yes")
      allowed(found.may_change)
      note("here" => "yes") if found.ours
      settle(Outbox::MARK => found.mark) if found.mark
      @whole = !found.bakery
      open
    end

    def open
      @stranger = false
      @open = true
      @offered = {}
      @cloud.open(@ledger.place)
      @cloud.make unless @ledger["made"] || guest?
      @cloud.fetch
      offer
      tell
    end

    # The bakery is another owner's than the account.
    def turn_away
      @stranger = true
      stand_still
    end

    def close
      @open = false
      @cloud.close
    end

    # NotKept is what a full disk makes of a change or a photo.
    def fail_for(error)
      @fault = [NotKept, Errno::ENOSPC, Errno::EDQUOT].any? { |full| full === error } ? :disk : :broken
      @tried_at = @clock.call
      stand_still
    end

    # Nothing more comes until somebody does something, or the sharing is tried again.
    def stand_still
      close
      tell
      answer_waiting
    end

    # Nothing leaves before all that iCloud has is here, since that can be the same things, and
    # nothing but the mark before that is there.
    def offer
      return unless @open && @whole && !@fault && @folder.book.may_change

      names = (@outbox.about? ? @outbox.names : [Outbox::MARK]).lazy.reject { |name| @offered.key?(name) || @stuck.key?(name) }.first(OFFER - @offered.size)
      names.each { |name| @offered[name] = true }
      @cloud.offer(names) if names.any?
    end

    # Only a customer who is forgotten makes two of one change.
    def taken(name, theirs)
      return sent(name => theirs) if name == Outbox::MARK

      parcel = @outbox[name] or return
      return settle(name => Outbox::THERE) if parcel.kind == :photo

      text = Outbox.with_fewer_words(parcel.content, theirs)
      return settle(name => parcel.content) if JSON.parse(text) == JSON.parse(theirs)

      @cloud.answer(name, text)
      offer
    end

    def change(text)
      Change.from(JSON.parse(text, freeze: true))
    rescue JSON::ParserError, KeyError, TypeError, NoMethodError
      nil
    end

    def settle(found)
      @outbox.settle(found)
    rescue SystemCallError => e
      fail_for(e)
    end

    # Keeps who is in it, so that a device without a network can still say so at its next start.
    def remember(members)
      @members = members
      may = JSON.generate(members.transform_values(&:may_change))
      note("members" => may) unless may == (@ledger["members"] || "{}")
    end

    def last_known = JSON.parse(@ledger["members"] || "{}").transform_values { |may_change| Member.new("", may_change) }

    def note(words)
      @ledger.note(words)
    rescue SystemCallError => e
      fail_for(e)
    end
  end
end
