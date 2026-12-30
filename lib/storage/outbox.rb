# frozen_string_literal: true

require "json"
require "securerandom"
require "zlib"
require_relative "shareable"

module Bakery
  # Something that one device sends to the others, under a name that nothing else has: a
  # :change, with its text; a :photo, with the path of a file that has it; or a :gone, for a
  # photo that nobody may keep.
  Parcel = Data.define(:kind, :name, :content)

  # What this device has yet to share, worked out from the journal and the ledger. So it is
  # the same after the program ended, whenever that was.
  class Outbox
    THERE = "there"
    GONE = "gone"
    # The name of the mark, a change that writes nothing and is another in each bakery that
    # iCloud ever had. It goes there before all else. So a device that comes back after the
    # bakery was deleted and shared again can tell, and doesn't go by its old ledger.
    MARK = "bakery"

    # The text of a change, of two that differ only in the words that somebody forgot. What
    # either of them has no more is gone.
    def self.with_fewer_words(ours, theirs)
      change = Change.from(JSON.parse(theirs))
      writes = change.writes.merge(Change.from(JSON.parse(ours)).writes) do |_, there, here|
        there.merge(here) { |_, one, other| one.value.nil? ? one : other }
      end
      JSON.generate(change.with(writes:).to_json_hash)
    end

    # `folder` is the bakery's Folder, and `ledger` its Ledger.
    def initialize(folder, ledger)
      @folder = folder
      @ledger = ledger
      @shareable = Shareable.new
      @waiting = {}
      @entered = []
    end

    # The ids of the first changes that somebody entered, which no other bakery has.
    attr_reader :entered

    # Takes a change of the journal. They come in their order.
    def take(change)
      shared = @shareable.call(change) or return
      @entered << shared.id unless shared.beginning? || @entered.size >= 100
      text = JSON.generate(shared.to_json_hash)
      wait(:change, shared.id, text) unless @ledger[shared.id] == sum(text)
      take_photos(text)
      shared.writes.each_value { |fields| take_gone(fields) }
    end

    # The names of what waits, in the order in which it came.
    def names = @waiting.keys
    def size = @waiting.size
    # The ids of the changes among them.
    def changes = @waiting.each_value.select { |parcel| parcel.kind == :change }.map(&:name)

    # Whether the ledger is about the bakery with that mark, or, without one, about any that
    # has a mark.
    def about?(mark = nil) = mark ? @ledger[MARK] == sum(mark) : !@ledger[MARK].nil?

    # What waits under a name, or nil. A photo that isn't here any more waits no longer.
    def [](name)
      return mark if name == MARK

      parcel = @waiting[name]
      return parcel unless parcel&.kind == :photo

      file = @folder.photos.file(name)
      file ? parcel.with(content: file) : @waiting.delete(name) && nil
    end

    # Notes what iCloud has of each name: the text of a change, THERE for a photo, or GONE.
    # What waits under a name waits on when that is something else.
    def settle(found)
      @ledger.note(found.to_h { |name, content| [name, [THERE, GONE].include?(content) ? content : sum(same_as_ours(name, content))] })
      found.each_key { |name| @waiting[name]&.then { |parcel| @waiting.delete(name) if settled?(parcel) } }
    end

    private

    # In the form of a change, which a version that doesn't know the mark keeps as any other.
    def mark
      @mark ||= Parcel.new(:change, MARK, JSON.generate(Change.new(id: "#{MARK}-#{SecureRandom.alphanumeric(12)}", at: 0, act: "Share the Bakery", writes: {}).to_json_hash))
    end

    def wait(kind, name, content = nil) = @waiting[name] = Parcel.new(kind, name, content)

    # Those of the text of a change, whichever field has them.
    def take_photos(text) = Photos.names_in(text).each { |name| wait(:photo, name) if @ledger[name] != THERE && @folder.photos.file(name) }

    def take_gone(fields)
      gone = fields["photos_gone"]&.value or return
      @folder.gone(gone.reject { |name| @ledger[name] == GONE }).each { |name| wait(:gone, name) }
    end

    def settled?(parcel) = @ledger[parcel.name] == (parcel.kind == :change ? sum(parcel.content) : { photo: THERE, gone: GONE }[parcel.kind])

    # A later version of the app can write the same change in another order.
    def same_as_ours(name, text)
      ours = @waiting[name]&.content
      ours && ours != text && JSON.parse(ours) == JSON.parse(text) ? ours : text
    end

    def sum(text) = format("%08x", Zlib.crc32(text))
  end
end
