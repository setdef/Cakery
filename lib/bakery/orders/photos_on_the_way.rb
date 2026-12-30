# frozen_string_literal: true

require_relative "../common/output"

module Bakery
  # The pictures that somebody chose for orders and that have yet to arrive, as one that is in
  # iCloud has to, and one at most for each. An order is known by what edits it, which answers
  # `photo_key`, and `photo_moved` as this tells it that something changed.
  #
  # What brings a picture answers `bring`, which calls its block once, on the thread of the
  # screens, with the bytes of the picture, or with nil and why there are none, :not_a_picture or :not_loaded, and `stop`.
  class PhotosOnTheWay
    # After a fault, which whoever looks into it hears of too.
    NOT_KEPT = Output::Reason.new(kind: :photo_fault)

    def initialize
      @coming = {}
      @troubles = {}
    end

    # Starts to bring a picture, in the place of one that is on its way. The block gets its bytes,
    # and gives why it couldn't keep them, or nil.
    def bring(edit, source, &keep)
      stop(edit)
      key = edit.photo_key
      @coming[key] = [source, edit]
      asked = false
      begin
        source.bring { |bytes, trouble| arrive(key, source, bytes, trouble, &keep) }
        asked = true
      ensure
        forget(key, NOT_KEPT) unless asked
        # Only now does the source know how far it is, for whoever shows that.
        edit.photo_moved
      end
    end

    # What brings the picture, or nil.
    def coming(edit) = @coming[edit.photo_key]&.first
    # Why the last one didn't come, an Output::Reason, or nil.
    def trouble(edit) = @troubles[edit.photo_key]

    def stop(edit)
      key = edit.photo_key
      source, = @coming.delete(key)
      told = @troubles.delete(key)
      source&.stop
      edit.photo_moved if source || told
    end

    def stop_all = @coming.values.each { |_, edit| stop(edit) }

    private

    # One that somebody stopped, or chose another in the place of, can still arrive.
    def arrive(key, source, bytes, why)
      coming, edit = @coming[key]
      return unless coming.equal?(source)

      trouble = NOT_KEPT
      begin
        trouble = why ? Output::Reason.new(kind: why) : bytes && yield(bytes)
      ensure
        forget(key, trouble)
        edit.photo_moved
      end
    end

    def forget(key, trouble)
      @coming.delete(key)
      @troubles[key] = trouble if trouble
    end
  end
end
