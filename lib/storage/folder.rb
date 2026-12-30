# frozen_string_literal: true

require_relative "book"
require_relative "coming_back"
require_relative "ledger"
require_relative "locked_copy"
require_relative "membership"
require_relative "photos"
require_relative "plain_copy"
require_relative "records"
require_relative "sense"
require_relative "show_all"

module Bakery
  # The folder with all that the bakery keeps: its journal and its photos. The owner can
  # make a copy of it, and bring one back.
  #
  # The app never deletes or writes over a journal that it takes out of use. It sets it
  # aside in the folder, until somebody asks the bakery to forget them.
  class Folder
    ASIDE = "Set Aside"

    attr_reader :path, :book, :photos
    # The Membership of somebody else's bakery, or nil when it belongs to whoever has the device.
    attr_reader :membership

    # Opens the folder, and begins an empty bakery where there is none. Raises a CannotOpen
    # when that isn't possible, and changes nothing then.
    def initialize(path, clock: -> { Time.now })
      @path = path
      @clock = clock
      @photos = Folder.photos(path)
      @staying_out = {}
      @membership = NotUnderstood.guard { Membership.in(path) }
      journal = Journal.open(path)
      ComingBack.settle(path)
      @book = NotUnderstood.guard { Book.new(journal, clock:, by: membership&.me) }
      book.may_change = membership.nil? || membership.may_change
      # The program can have ended before they were deleted, and a copy can bring them back.
      delete_photos
    rescue CannotOpen, SystemCallError => e
      journal&.close
      # Another copy of the app can be bringing one back just now.
      ComingBack.settle(path) if e.is_a?(CannotOpen) && !e.is_a?(InUse)
      raise
    end

    def self.photos(path) = Photos.new(File.join(path, "Photos"))

    # Goes on after damage with the changes that can be read.
    def self.go_on_without_damage(path) = exchange(path, Journal.changes(File.join(path, Journal::NAME)))

    # Begins with nothing. What there was is set aside.
    def self.begin_anew(path) = exchange(path, [])

    # The LongWork of putting a copy in the place of what the folder has, with the password of one
    # that is locked. The folder can be open until the block is called, which has to close it. A copy
    # that can't be read whole raises a CannotOpen, and changes nothing. Whoever was forgotten since
    # the copy was made stays forgotten.
    def self.bring_back(copy, path, password = nil, &closing) = LongWork.new { |turns| ComingBack.new(path, copy, turns).call(password) { closing&.call } }

    # From this size on, in bytes, a Mac takes most of a second to read what a journal has after
    # its Checkpoint.
    LONG = 10_000_000

    # Whether somebody has to wait while a folder is opened.
    def self.takes_long?(path) = File.size?(File.join(path, Journal::NAME)).to_i - Checkpoint.in(path)&.place&.size.to_i > LONG

    # Whether there is a bakery in a folder.
    def self.here?(path) = File.exist?(File.join(path, Journal::NAME))

    # Deletes all of it, for whoever gives the device away.
    def self.erase(path) = FileUtils.rm_rf(path)

    # The LongWork of making a copy in a new folder.
    def copy_to(folder) = PlainCopy.make(path, folder)

    # The LongWork of making one that a password locks, in a file.
    def lock_copy(copy, password, **) = LockedCopy.lock(path, copy, password, **)

    # Forgets things for good, so that there is no undo: what they said is gone from the
    # journal, with their photos and all that was set aside. `gone` and `kept` have, by the things, the names of further photos and of
    # fields that say nothing of anybody.
    def forget(act, things, gone = {}, kept = {})
      records.tell(things) do
        book.forget(act, things, photos_of(things).merge(gone) { |_, ours, theirs| ours | theirs }, kept)
        delete_what_is_forgotten
        forget_what_stays_out
        true
      end
    end

    # Takes in changes that were made on another device, as Records#receive does, and returns those that
    # this version of the app can make no sense of, which stay out. Whoever was forgotten there is
    # forgotten here, also by one of these, and with orders that the other device hasn't heard of.
    def receive(changes)
      changes, strange = Sense.new(book.facts).split(book.unknown(changes))
      records.receive(changes)
      delete_what_is_forgotten if changes.any? { |change| Forgetting.in(change).any? }
      strange.each { |change| @staying_out[change.id] = change }
      forget_what_stays_out
      forget_here(orders_of_the_forgotten)
      strange
    end

    # Notes whether somebody may change this bakery of another's, or only look at it.
    def allow(may_change)
      return if membership.nil? || membership.may_change == may_change

      @membership = membership.with(may_change:)
      membership.keep_in(path)
      book.may_change = may_change
      records.read_again
    end

    # Takes changes out again that nobody else has, by their ids.
    def leave_out(ids)
      book.leave_out(ids)
      records.read_again
    end

    # Keeps a photo that another device shared, unless it is of a customer who was forgotten
    # meanwhile.
    def receive_photo(name, bytes) = (photos.receive(name, bytes) if gone([name]).empty?)

    # Which of some photos nobody may keep, by their names, since the customer asked for that. One that
    # something else has stays.
    def gone(names)
      gone = names & book.facts.values("photos_gone").flatten.grep(Photos::NAME)
      gone.empty? ? gone : gone - book.facts.having(gone)
    end

    # The bakery in the folder. One that is new to the owner has yet to begin
    # (BeginBakery#new?). What a Checkpoint has could be shown as this version of the app made it.
    def records
      @records ||= NotUnderstood.guard { Records.new(book, photos:, clock: @clock).tap { |records| ShowAll.new(records).call(book.fresh) } }
    rescue NotUnderstood
      close
      raise
    end

    # Does a little of what lets the folder open quickly the next time, as Book#prepare does.
    def prepare = book.prepare
    def close = book.close

    # Gives the journal that there is now a second name, before another takes its first, and deletes
    # what is only about this one.
    def self.set_aside(path)
      now = File.join(path, Journal::NAME)
      if File.exist?(now)
        aside = File.join(path, ASIDE)
        FileUtils.mkdir_p(aside)
        File.link(now, File.join(aside, "#{Time.now.strftime('%Y-%m-%d %H.%M.%S.%L')}.jsonl"))
      end
      Ledger.forget(path)
      Checkpoint.forget(path)
    end

    class << self
      private

      def exchange(path, changes)
        set_aside(path)
        Journal.write(File.join(path, Journal::NAME), changes)
      end
    end

    private

    # Forgets things that another device said to, by a change of this one's. `gone` and `kept` are what that device knows of.
    def forget_here(things, gone = {}, kept = {}) = (forget("Forget Customer", things, gone, kept) if things.any?)

    # Forgets what the changes have of somebody that stay out themselves: whoever they forget, and the
    # photos of whoever is forgotten already. They come again at each start of the app.
    def forget_what_stays_out
      @staying_out.each_value do |change|
        things = change.writes.select { |key, fields| fields["forgotten"]&.value || forgotten?(key, fields) }.transform_values { |fields| Photos.names_in_fields(fields) }
        things = things.reject { |key, names| book.facts[key].then { |fields| fields["forgotten"] && (names - fields["photos_gone"].to_a).empty? } }
        forget_here(things.keys, things, things.to_h { |key, _| [key, Forgetting.names(change.writes.fetch(key)["kept"]&.value)] })
      end
    end

    # Whether a thing is forgotten here, or an order of somebody who is.
    def forgotten?(key, fields) = book.facts[key]["forgotten"] || book.facts[["customer", fields["customer"]&.value.to_s]]["forgotten"] || false

    # The kinds and the ids of orders that still say more than those of a forgotten customer may.
    def orders_of_the_forgotten
      forgotten = book.facts.all("customer").select { |_, fields| fields["forgotten"] }
      return [] if forgotten.empty?

      book.facts.all("order").select { |_, fields| forgotten.key?(fields["customer"]) && !fields["forgotten"] }.map { |id, _| ["order", id] }
    end

    def delete_photos = gone(photos.names).each { |name| photos.delete(name) }

    def delete_what_is_forgotten
      delete_photos
      FileUtils.rm_rf(File.join(path, ASIDE))
    end

    # Every photo that things ever had, in whichever field, by the kind and the id of each. Only the changes
    # that name one of the things are read, among those of years.
    def photos_of(things)
      photos = things.to_h { |key| [key, []] } #: Hash[thing, Array[String]]
      id = Regexp.union(things.map { |_, one| JSON.generate(one) })
      Journal.texts(File.join(path, Journal::NAME)).each do |text|
        next unless id.match?(text)

        Journal.change(text).writes.each { |key, fields| photos[key] |= Photos.names_in_fields(fields) if photos.key?(key) }
      end
      photos.reject { |_, names| names.empty? }
    end
  end
end
