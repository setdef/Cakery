# frozen_string_literal: true

require "digest"
require_relative "journal"

module Bakery
  # The photos of the orders, each in a file that is named for what is in it. An order has
  # the name, which stays the same wherever the folder goes and on every device. A photo
  # stays when an order lets go of it, so that an undo finds it again.
  class Photos
    NAME = /\A\h{64}\z/
    # The same as JSON has it. A later version of the app can put one into any field, or anywhere in it.
    IN_JSON = /"([0-9a-f]{64})"/
    # How much of a journal is searched at once, in bytes, which takes a few milliseconds, and how much
    # of a name can be at the end of that.
    PIECE = 1 << 18
    CUT = 65

    def self.name(bytes) = Digest::SHA256.hexdigest(bytes)

    # The names of photos in a text of JSON, each once, and in the values that a change wrote to a thing.
    def self.names_in(json) = json.scan(IN_JSON).flatten.uniq
    def self.names_in_fields(fields) = names_in(JSON.generate(fields.each_value.map(&:value)))

    # The names in the first bytes of a journal, which is then at its beginning again. The block is called
    # after each piece.
    def self.names_in_journal(journal, size)
      names = [] #: Array[String]
      end_of_last = "".b
      while size.positive? && (bytes = journal.read([PIECE, size].min))
        size -= bytes.bytesize
        names |= names_in(end_of_last + bytes)
        end_of_last = bytes.byteslice(-CUT..) || bytes
        yield
      end
      journal.rewind
      names
    end

    def initialize(folder) = @folder = folder

    # Keeps a picture, and returns its name once it is on the drive.
    def put(bytes)
      name = Photos.name(bytes)
      Journal.write_file(path(name), [bytes]) unless self[name]
      name
    rescue SystemCallError => e
      raise NotKept.new(:photo_not_saved, e.message)
    end

    # Keeps what came from another device under a name, unless the picture is here.
    def receive(name, bytes)
      Journal.write_file(path(name), [bytes]) unless self[name]
    rescue SystemCallError => e
      raise NotKept.new(:photo_not_saved, e.message)
    end

    # The names of all that are here.
    def names = Dir.exist?(@folder) ? Dir.children(@folder).grep(NAME) : []

    # Whether what is here under a name is something else, as when only a part of it arrived.
    # `put` puts that right.
    def damaged?(name) = here?(name) && !self[name]

    # The bytes of a picture, or nil when it isn't here, or not as it was.
    def [](name)
      bytes = File.binread(path(name)) if here?(name)
      bytes if bytes && Photos.name(bytes) == name
    end

    # How many bytes the file of a name has, or 0 where there is none.
    def size(name) = here?(name) ? File.size(path(name)) : 0

    # Takes the file of a picture over, which is gone from where it was.
    def take_over(name, file) = self[name] ? File.delete(file) : FileUtils.mkdir_p(@folder) && File.rename(file, path(name))

    # The path of the file with a picture, or nil when it isn't here, or not as it was.
    def file(name) = self[name] && path(name)

    def delete(name) = here?(name) && FileUtils.rm_f(path(name))

    private

    # Whether there is a file for a name, however damaged. What an order has as its photo can be
    # anything, since a change can come from another device, or a copy from anybody. No file has a name
    # that is none, so the bakery opens all the same.
    def here?(name) = NAME === name && File.exist?(path(name))

    # A name can come from another device.
    def path(name) = NAME.match?(name) ? File.join(@folder, name) : raise(ArgumentError, "#{name.inspect} isn't the name of a photo")
  end

  # Photos that are gone with the program, for a bakery to try things on.
  class NoPhotos
    def initialize = @photos = {}
    def put(bytes) = Photos.name(bytes).tap { |name| @photos[name] = bytes }
    def [](name) = @photos[name]
    def damaged?(_name) = false
    def delete(name) = @photos.delete(name)
  end
end
