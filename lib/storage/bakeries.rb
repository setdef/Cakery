# frozen_string_literal: true

require "digest"
require "json"
require_relative "keeper"
require_relative "membership"

module Bakery
  # The bakeries that somebody has on this device, each in a folder of its own, so that nothing
  # of one gets into another: the one that belongs to them, and those that others let them into.
  # One of them is open.
  class Bakeries
    # Where those of others are, below the folder of the one that belongs to whoever has this
    # device, and where the notes are of what is open and of what has ended.
    OTHERS = "Shared with Me"
    NOTES = "Bakeries.json"

    # What to tell somebody about a bakery of another's: what it is called, whether they are out
    # of it, and what they did that never got there, each a Sharing::Lost.
    Word = Data.define(:name, :out, :lost)

    attr_reader :path

    # The block gives the way to share a bakery, by its Membership or by nil for the one that
    # belongs to whoever has this device. It gives nil where the app can't share.
    def initialize(path, &cloud)
      @path = path
      @cloud = cloud
      delete_what_is_left
    end

    # The Memberships in the bakeries of others, by the ids of these here.
    def others = folders.to_h { |id| [id, Membership.in(place(id))] }.compact
    # The id of the one that is open, or nil for the one that belongs to whoever has this device.
    def here = notes["here"].then { |id| id if id && Membership.in(place(id)) }
    # What that one was called when somebody last left it for another.
    def own_name = notes["own_name"].to_s

    # The Keeper of the one that is open.
    def keeper = here.then { |id| Keeper.new(id ? place(id) : path, cloud: @cloud&.call(id && Membership.in(place(id)))) }

    # Opens another from now on, by its id, or with nil the one that belongs to whoever has this
    # device.
    def go_to(id) = note("here" => id)

    # Notes what the one that is open is called, for when another is.
    def call_it(name)
      id = here or return note("own_name" => name)
      membership = others.fetch(id)
      membership.with(name:).keep_in(place(id)) unless membership.name == name
    end

    # Notes that somebody was let into a bakery, perhaps once more, and returns its id.
    def join(membership)
      id = Digest::SHA256.hexdigest([membership.owner, membership.zone].join("/"))[0, 16].to_s
      membership = membership.with(name: others[id]&.name.to_s) if membership.name.empty?
      membership.keep_in(place(id))
      id
    end

    # Deletes all of a bakery of another's, once somebody is no longer in it.
    def leave(id)
      note("here" => (here unless here == id))
      File.delete(File.join(place(id), Membership::FILE))
      delete_what_is_left
    end

    # Keeps what to tell somebody of a bakery of another's until they heard it, also when the
    # program ends before that. Once they are `out` of it, that is all that is left of it here.
    def tell(id, lost, out:)
      before = words[id]&.fetch("lost").to_a
      note("words" => { **words, id => { "name" => others.fetch(id).called, "out" => out, "lost" => before | lost.map { |one| [one.act, one.at] } } })
    end

    # The first Word that nobody has heard yet, or nil. Whoever asks has heard it then.
    def word
      _, one = words.first
      return unless one

      note("words" => words.drop(1).to_h)
      Word.new(one["name"], one["out"], one["lost"].map { |act, at| Sharing::Lost.new(act, at) })
    end

    private

    def place(id) = File.join(path, OTHERS, id)
    def folders = Dir.exist?(File.join(path, OTHERS)) ? Dir.children(File.join(path, OTHERS)).sort : []

    # A folder without a Membership is one that the end of the program kept from being deleted.
    def delete_what_is_left = folders.each { |id| FileUtils.rm_rf(place(id)) unless File.exist?(File.join(place(id), Membership::FILE)) }

    def words = notes["words"] || {}

    def notes
      file = File.join(path, NOTES)
      File.exist?(file) ? JSON.parse(File.read(file, encoding: "UTF-8")) : {}
    rescue JSON::ParserError
      {}
    end

    def note(more) = Journal.write_file(File.join(path, NOTES), [JSON.generate({ **notes, **more })])
  end
end
