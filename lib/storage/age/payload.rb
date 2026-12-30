# frozen_string_literal: true

module Bakery
  module Age
    # What comes after the header is in chunks, each sealed by itself. The nonce of each has its place
    # and whether it is the last, so none can be moved, given twice, or left out.
    CHUNK = 65_536
    # The bytes before the first chunk, other ones for each file.
    NONCE = 16

    def self.chunk_key(key, nonce) = Ciphers.derive(key, "payload", salt: nonce)
    def self.chunk_nonce(place, last) = [place, last ? 1 : 0].pack("x3Q>C")

    # Seals what somebody writes, chunk by chunk. `close` it, or the file has no end.
    class Writer
      # How many bytes it was given.
      attr_reader :pos

      def initialize(io, key, nonce: SecureRandom.bytes(NONCE))
        @io = io
        @key = Age.chunk_key(key, nonce)
        @place = 0
        @pos = 0
        @waiting = "".b
        io.write(nonce)
      end

      # Only what follows a chunk shows that it isn't the last, so a full one waits.
      def write(bytes)
        @pos += bytes.bytesize
        @waiting << bytes.b
        seal(@waiting.slice!(0, CHUNK).to_s, last: false) while @waiting.bytesize > CHUNK
        bytes.bytesize
      end

      def close = seal(@waiting, last: true)

      private

      def seal(chunk, last:)
        @io.write(Ciphers.seal(@key, chunk, Age.chunk_nonce(@place, last)))
        @place += 1
      end
    end

    # Reads what a Writer sealed, as from a file. It gives no byte of a chunk that isn't as it was,
    # and raises a Broken there. That can be at the very end, so read until there is no more.
    class Reader
      # How many bytes it has given.
      attr_reader :pos

      def initialize(io, key)
        nonce = io.read(NONCE).to_s
        raise NotAge if nonce.bytesize < NONCE

        @io = io
        @key = Age.chunk_key(key, nonce)
        @place = 0
        @pos = 0
        @ready = "".b
        @last = @done = false
      end

      # As many bytes as there are, up to `size`, or nil at the end. Without a size, all of them.
      def read(size = nil)
        read_on until @done || (size && @ready.bytesize >= size)
        return if size&.positive? && @ready.empty?

        bytes = @ready.slice!(0, size || @ready.bytesize).to_s
        @pos += bytes.bytesize
        bytes
      end

      # Whether there is no more, which it finds out by reading on.
      def eof?
        read_on until @done || !@ready.empty?
        @ready.empty?
      end

      private

      def read_on
        sealed = @io.read(CHUNK + Ciphers::TAG)
        return @done = sealed.nil? || raise(Broken) if @last

        bytes = unseal(sealed.to_s)
        # The last one has something in it, unless all of the file is empty.
        raise Broken if bytes.nil? || (bytes.empty? && @place.positive?)

        @place += 1
        @ready << bytes
      end

      # Only its nonce says of a full chunk whether it is the last.
      def unseal(sealed)
        bytes = Ciphers.unseal(@key, sealed, Age.chunk_nonce(@place, false)) if sealed.bytesize == CHUNK + Ciphers::TAG
        @last = bytes.nil?
        bytes || Ciphers.unseal(@key, sealed, Age.chunk_nonce(@place, true))
      end
    end
  end
end
