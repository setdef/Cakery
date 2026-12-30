# frozen_string_literal: true

require "securerandom"

module Bakery
  # What the repositories save during an act, which goes into the book as one change once the act is over, and can be
  # undone as one. An act that saves nothing leaves nothing.
  class UnitOfWork
    # `records` answers `write`, `put_back`, and `keep`, as Records does.
    def initialize(records) = @records = records

    # Calls the block, in which repositories save. Returns what undoes the act, or nil where it changed nothing.
    def act(name)
      raise ArgumentError, "an act goes on already" if @saved

      saved = @saved = {} #: Hash[thing, untyped]
      yield
      @saved = nil
      @records.write(name, saved) if saved.any?
    ensure
      @saved = nil
    end

    # Undoes an act, and returns what does it again.
    def put_back(name, undo) = @records.put_back(name, undo)

    # Notes a thing, or some parts of one, by their names.
    def save(kind, id, written)
      saved = @saved or raise ArgumentError, "somebody saves outside of an act"
      saved[[kind, id]] = written
    end

    # Has things of the sample be the bakery's own from now on.
    def keep(act, things) = @records.keep(act, things)

    # An id for another thing, which no other device gives out.
    def next_id = SecureRandom.alphanumeric(12)
  end
end
