# frozen_string_literal: true

require_relative "boundary"
require_relative "../not_kept"
require_relative "../common/telling_reasons"
require_relative "copy_under_way"
require_relative "judge_password"
require_relative "output"
require_relative "../customers/keep_customers"
require_relative "../staff/name_people"
require_relative "../staff/remind_staff"
require_relative "../pickups/keep_pickups"
require_relative "../search/keep_search"
require_relative "begin_bakery"
require_relative "../staff/share_bakery"
require_relative "../orders/photos_on_the_way"

module Bakery
  # Somebody opens the bakery that this device keeps, begins one, goes on after damage, makes a
  # copy of all of it, or brings one back.
  #
  # `keeper` keeps the bakery, in whatever way. It answers these:
  #
  # - `records` gives the Records of the bakery, all repositories of it among them, and raises a CannotOpen when it can't.
  # - `go_on_without_damage` and `begin_anew` put another in its place, and set aside what was there.
  #   So does `bring_back(copy, password)`, in pieces, as CopyUnderWay has it. The bakery stays open
  #   until that calls its block, right before the end, and is closed then. `password` is nil for a
  #   copy that none locks.
  # - `copy_to(path)` makes a copy, in pieces too, and `forget(act, customer, orders)` forgets a customer for good.
  # - `lockable?` says whether it can lock one with a password and open such a one, and `locked?(path)`
  #   whether a password locks the one at a path.
  #   `lock_copy(path, password)` locks one in pieces.
  # - `sharing(prepare, named)` gives what shares it, or nil.
  # - `takes_long?` says whether somebody has to wait for `records`, and `prepare` does a little of what
  #   lets it come quickly the next time. It says whether there is more to do.
  # - `copyable?` says whether whoever has this device may copy it, and `close` closes it.
  # - `path` and `aside` say where all of it is, for an owner who can get there.
  class OpenBakery
    # The domain of the search's results of the bakery that belongs to whoever has this device.
    OWN = "own"

    # Why it can't open, by `kind`: :damaged, :not_understood, :closed for what can pass, or :fault for what nobody foresaw. The `reason`,
    # an Output::Reason, says more.
    Trouble = Data.define(:kind, :reason)

    # What of the bakery is open: its Records, and the ShareBakery for it. `reminders` is what reminds
    # whoever has this device of what is due in whichever is open.
    attr_reader :keeper, :share, :reminders
    # What keeps the pickups of the bakery that is open in a calendar, where that is the owner's.
    attr_reader :pickups
    # What keeps the system's search of this device in step with its bakeries.
    attr_reader :search

    # The pictures that are on their way to orders of the bakery that is open.
    attr_reader :photos

    # `sample` fills the Records of a bakery for whoever looks around in it. `log` hears by `error` of whatever
    # keeps the bakery from opening, for whoever looks into it. `bakeries` has those of others
    # that somebody was let into (Bakeries), and `keeper` is then the one of whichever is open.
    #
    # `invitations` lets somebody into those, and out. `accept(invitation)` gives its block a
    # Membership, or nil and why there is none, by a key of WorkTogether::REASONS. `leave(membership)`
    # gives its block nil, or why that wasn't possible.
    #
    # `fetching` gets a copy that has yet to come to this device: `call(path)` gives what AfterFetching
    # takes, or nil when there is nothing to wait for.
    #
    # `reminders` is a RemindStaff, `pickups` a KeepPickups, and `search` a KeepSearch, which
    # outlast each bakery that is open.
    def initialize(keeper, sample:, log: nil, bakeries: nil, invitations: nil, reminders: RemindStaff.new(nil), pickups: KeepPickups.new(nil), search: KeepSearch.new, fetching: ->(_path) {})
      @keeper = keeper
      @bakeries = bakeries
      @invitations = invitations
      @reminders = reminders
      @pickups = pickups
      @search = search
      @sample = sample
      @photos = PhotosOnTheWay.new
      @fetching = fetching
      @log = log
    end

    def records = keeper.records
    # What begins it, for as long as nobody has.
    def beginning
      records = self.records
      BeginBakery.new(ingredients: records.ingredients, flavors: records.flavors, orders: records.orders, acts: records.acts)
    end
    def takes_long? = keeper.takes_long?
    # Whether whoever has this device may copy it and bring a copy back, which is up to the bakery's owner.
    def copyable? = keeper.copyable?
    # Whether one is open.
    def open? = !share.nil?
    # Does a little of what lets the bakery open quickly the next time. Returns whether there is more
    # to do. Call it again and again once the bakery is open, with time for somebody's acts between.
    def prepare = keeper.prepare

    # Each of these gives nil, or the Trouble that there is. What can't be read is set aside.
    def open
      stop_sharing
      # What the search has of a bakery that the device no longer has goes, though none opens.
      tell_search(nil)
      attempt do
        records = self.records
        sharing = keeper.sharing(KeepCustomers.new(customers: records.customers, orders: records.orders), NamePeople.new(staff: records.staff, acts: records.acts))
        @share = share = ShareBakery.new(sharing, beginning:, flavors: records.flavors, permission: records.staff)
        share.watch { take_in(share) if share == @share }
        reminders.about(records)
        pickups.about(records, owner: membership.nil?)
        tell_search(records)
      end
    end

    # The bakeries that there are to go to, the one of whoever has this device first, or none
    # until somebody lets them into another.
    def places
      bakeries = @bakeries or return []
      note_name
      others = bakeries.others
      return [] if others.empty?

      here = bakeries.here
      places = others.map { |id, membership| Output::Place.new(id, membership.called, id == here) }
      # Until somebody names them, two bakeries have one name.
      own = places.any? { |one| one.name == bakeries.own_name } ? "#{bakeries.own_name}, Yours" : bakeries.own_name
      [Output::Place.new(nil, own, here.nil?), *places]
    end

    # Goes to another of them, by its id. Then `open` it.
    def go_to(id)
      bakeries = @bakeries or return
      note_name
      close { bakeries.go_to(id) }
    end

    # Lets somebody into the bakery of an invitation that they opened. The block gets nil once that
    # bakery waits to be opened, or why they aren't in it.
    def accept(invitation)
      @invitations&.accept(invitation) do |membership, why|
        join(membership) if membership
        yield why
      rescue SystemCallError => e
        note(e)
        yield :disk
      end
    end

    # Lets whoever has this device out of the bakery of another's that is open. The block gets true
    # once all that they had of it is gone, and theirs waits to be opened, or false when iCloud
    # couldn't hear of it. Whoever leaves needn't hear that they are out.
    def leave
      membership = self.membership or return
      @invitations&.leave(membership) do |why|
        # The bakery can have ended meanwhile, and iCloud then has nothing to leave.
        left = why.nil? || why == :gone
        delete_this_one if left && self.membership == membership
        yield left
      end
    end

    # The Membership of the bakery of another's that is open, or nil.
    def membership = @bakeries&.then { |bakeries| bakeries.others[bakeries.here] }

    # Calls the block once somebody is no longer in the bakery that is open. All that they had of
    # it is gone then, and theirs waits to be opened.
    def when_ended(&block) = @when_ended = block

    # What somebody has yet to hear of a bakery of another's (Bakeries::Word), or nil. They hear it
    # once.
    def word = @bakeries&.word

    def go_on_without_damage = attempt { keeper.go_on_without_damage } || open
    def begin_anew = attempt { keeper.begin_anew } || open
    # What somebody chooses who has no bakery yet.
    def begin_empty = attempt { beginning.call }
    def look_around = attempt { @sample.call(records) }

    # Something else went wrong as the app opened.
    def fault(error)
      note(error)
      trouble(:fault, error)
    end

    # Whether somebody can lock a copy here, whether they can open one, for which nobody has to judge a
    # password, and whether a password locks the one at a path.
    def lockable? = opens_locked? && JudgePassword.possible?
    def opens_locked? = keeper.lockable?
    def locked?(path) = keeper.locked?(path)

    # What says of a password whether it is too easy to guess, for somebody who knows the bakery.
    def judge_password = JudgePassword.new([records.settings.name])

    # Each gives a CopyUnderWay. The copy has the bakery as it is now, and somebody can go on in it.
    def copy_to(path) = CopyUnderWay.new(method(:note_of_copy)) { keeper.copy_to(path) }
    def lock_copy(path, password) = CopyUnderWay.new(method(:note_of_copy)) { keeper.lock_copy(path, password) }
    # That of putting the copy at a path in the place of the bakery, which stays open until then. Once
    # there is no more to do, `open` the bakery unless it is `open?` still. Another bakery that takes this
    # one's place ends it. What of a folder has yet to come from iCloud comes first.
    def bring_back(copy, password = nil)
      come_back do
        fetching = @fetching.call(copy)
        fetching ? AfterFetching.new(fetching) { replace(copy, password) } : replace(copy, password)
      end
    end

    # That of getting a copy in one file from iCloud, or nil when there is nothing to wait for. Nobody can
    # tell before that whether a password locks it.
    def fetch(copy)
      fetching = @fetching.call(copy) unless File.directory?(copy)
      come_back { AfterFetching.new(fetching) } if fetching
    end

    private

    def come_back(&)
      @coming_back&.stop
      @coming_back = CopyUnderWay.new(method(:note_of_copy), &)
    end

    def replace(copy, password)
      keeper.bring_back(copy, password) do
        photos.stop_all
        stop_sharing
      end
    end

    # Hears how the sharing stands. What somebody lost is written down before anything goes.
    def take_in(share)
      bakeries = @bakeries or return
      id = bakeries.here or return
      note_name
      out = share.ended?
      lost = share.lost
      bakeries.tell(id, lost, out:) if out || lost.any?
      return unless out

      delete_this_one
      @when_ended&.call
    end

    def join(membership) = go_to(@bakeries&.join(membership))

    # Deletes what there is here of the bakery of another's that is open.
    def delete_this_one = @bakeries&.then { |bakeries| bakeries.here&.then { |id| close { bakeries.leave(id) } } }

    # For when another bakery is open. The staff of one of another's may name it at any time. While none is open, the name
    # that was noted last holds, since reading it anew would open the bakery.
    def note_name
      return unless open?

      name = @bakeries&.here ? records.settings.given_name : records.settings.name
      @bakeries&.call_it(name) if name
    end

    # Puts the bakery that is open after the block in the place of the one before.
    def close
      @coming_back&.stop
      photos.stop_all
      stop_sharing
      reminders.about(nil)
      pickups.about(nil)
      tell_search(nil)
      keeper.close
      yield
      @keeper = @bakeries&.keeper || keeper
      # The block can have deleted one.
      tell_search(nil)
    end

    # The bakery that is open from now on, or nil for none, and all that the device has, each by
    # the domain that its results have in the search.
    def tell_search(records)
      here = @bakeries&.here || OWN
      others = @bakeries&.others&.keys || [] #: Array[String]
      search.about(records, domain: (here if records), domains: [OWN, *others])
    end

    # Two would share one bakery otherwise.
    def stop_sharing
      share&.stop
      @share = nil
    end

    def attempt
      yield
      nil
    rescue Damaged => e
      trouble(:damaged, e)
    rescue NotUnderstood => e
      note(e.cause || e)
      trouble(:not_understood, e)
    rescue CannotOpen, NotKept, SystemCallError => e
      trouble(:closed, e)
    rescue StandardError => e
      fault(e)
    end

    def trouble(kind, error)
      @log&.error(error, public: "The bakery can’t open.")
      Trouble.new(kind, TellingReasons.of(error))
    end

    def note_of_copy(error)
      note(error)
      @log&.error(error, public: "A copy can’t be made or brought back.")
    end

    # For whoever looks into it, since nobody at the bakery can do anything about it.
    def note(error) = $stderr.puts(error.full_message)
  end
end
