# frozen_string_literal: true

module Bakery
  # The ids of the changes that a book has. Those of years are read only once somebody asks for
  # one, as when a change comes from another device.
  class Known
    # `pieces` has blocks that each give some of the ids to begin with. The block given here gives
    # all of these, for when a piece makes no sense.
    def initialize(pieces = [], &again)
      @pieces = pieces
      @again = again
      @added = {}
    end

    def <<(id)
      @added[id] = true
      self
    end

    def include?(id) = @added.key?(id) || before.key?(id)

    # All of them, as blocks that each give some, so that whoever keeps them reads one piece at a time.
    # A block raises when its piece makes no sense.
    def pieces(size) = [*@pieces.map { |piece| -> { read(piece) } }, *[@before.to_h, @added].flat_map { |ids| ids.keys.each_slice(size).map { |some| -> { some } } }]

    private

    # Until all of them are there, each question asks for them again. An answer without some of them
    # would have the book take in changes that it has. What it read them from can go then.
    def before
      @before ||= first_ids.to_h { |id| [id, true] }.tap do
        @pieces = []
        @again = nil
      end
    end

    def first_ids
      @pieces.flat_map { |piece| read(piece) }
    rescue NoSense
      again = @again or raise
      again.call
    end

    def read(piece)
      ids = NoSense.guard(&piece)
      ids.is_a?(Array) && ids.all?(String) ? ids : raise(NoSense)
    end
  end
end
