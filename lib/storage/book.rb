# frozen_string_literal: true

require "securerandom"
require_relative "facts"
require_relative "forgetting"
require_relative "journal"
require_relative "reading"

module Bakery
  # The bakery's book: what it knows, and the journal that keeps it. Whatever is written
  # here is in the journal first, so nobody sees a change that isn't kept.
  class Book
    include Reading

    # What undoes a change: for each thing, its fields with the value before and after.
    Undo = Data.define(:things)

    class Undo
      # What undoes this change and a later one at once.
      def and(later) = with(things: things.merge(later.things) { |_, fields, others| fields.merge(others) { |_, (before, _), (_, after)| [before, after] } })
    end

    # `by` is the id of the person whose device this is, or nil when that is the bakery's owner.
    attr_reader :facts, :by
    # The kinds and the ids of what changed since the Checkpoint that the book was read from, or nil where
    # there was none, or one that this version of the app has yet to show.
    attr_reader :fresh
    # Whether that person may change anything.
    attr_accessor :may_change

    # `journal` has the changes that were made, and `add` for another. `clock` gives the time.
    def initialize(journal = NoJournal.new, clock: -> { Time.now }, by: nil)
      @journal = journal
      @by = by
      @may_change = true
      @clock = clock
      # Each start has an id of its own, so that no two devices give two changes one id,
      # even when one was set up from a copy of the other.
      @start = SecureRandom.alphanumeric(8)
      @count = 0
      read
    end

    # Calls the block with the changes that the journal has more, each time, before anybody
    # sees them.
    def watch(&block) = @watcher = block

    # Writes things by the kind and the id of each: all of one, or some parts of it, as Forms.of has
    # them. Returns what undoes it, or nil when every field has that value already. With `whole`, also writes
    # the fields that do.
    def write(act, things, whole: false)
      things = things.transform_values { |written| Forms.of(written) }
      different = whole ? things : things.to_h { |key, fields| [key, fields.reject { |field, value| settled?(key, field, value) }] }.reject { |_, fields| fields.empty? }
      return if different.empty?

      undo = Undo.new(different.to_h { |key, fields| [key, fields.to_h { |field, value| [field, [facts[key][field], value]] }] })
      take(change(act, different))
      undo
    end

    # Puts back what a change wrote, where that is still what the field has. What somebody
    # wrote there since stays, and so does what two devices have yet to agree on. Returns
    # what does the change again, or nil when nothing was left to put back.
    def put_back(act, undo)
      write(act, undo.things.to_h { |key, fields| [key, fields.select { |field, (_, after)| undone?(key, field, after) }.transform_values(&:first)] })
    end

    # Which of some changes the journal doesn't have, each once.
    def unknown(changes) = changes.reject { |change| @known.include?(change.id) }.uniq(&:id)

    # Takes in changes that were made elsewhere, each once, and all of them or none. Returns
    # those that the journal didn't have, or nil when it had them all.
    def receive(changes)
      others_have = unknown(changes)
      return if others_have.empty?

      forgets, others = others_have.partition { |change| Forgetting.in(change).any? }
      forgetting = Forgetting.new([*forgotten, *Forgetting.in(*forgets)])
      others = others.map { |change| forgetting.call(change) }
      forgets.empty? ? take(*others) : rewrite([*others, *forgets], forgetting)
      others_have
    end

    # Forgets what is personal in things, by the kind and the id of each, also in the changes
    # that were made before. So nothing undoes it. `photos` and `kept` are as Forgetting.of has them.
    def forget(act, things, photos = {}, kept = {})
      forgets = change(act, Forgetting.of(facts, things, photos, kept))
      rewrite([forgets], Forgetting.new([*forgotten, *Forgetting.in(forgets)]))
    end

    # Takes changes out again that nobody else has, by their ids, as if they had never been made.
    def leave_out(ids)
      end_draft
      @journal.rewrite([]) { |change| change unless ids.include?(change.id) }
      read
    end

    # Does a little of what lets the book be read quickly the next time. Returns whether there is
    # more to do. A change begins it anew.
    def prepare
      draft = @draft = @draft || @journal.draft(facts, @known) or return false
      more = draft.go_on
      @draft = nil unless more
      more
    end

    # The changes that were made, in the order in which they came here.
    def changes = @journal.changes
    def close
      end_draft
      @journal.close
    end

    private

    def take(*changes)
      end_draft
      @journal.add(*changes)
      changes.each { |change| know(change) }
      @watcher&.call(changes)
    end

    def end_draft = @draft = @draft&.give_up

    def rewrite(changes, forgetting)
      end_draft
      @journal.rewrite(changes) { |one| forgetting.call(one) }
      read
      @watcher&.call(changes)
    end

    # Learns all that the journal says.
    def read
      @facts, @known, later = @journal.known
      @fresh = @journal.shown? && facts.kinds.any? ? [] : nil
      later.each do |change|
        know(change)
        @fresh&.concat(change.writes.keys)
      end
    end

    def know(change)
      @known << change.id
      facts.take(change)
    end

    # What is forgotten already, as Forgetting.in gives it.
    def forgotten = facts.kinds.flat_map { |kind| facts.all(kind).select { |_, fields| fields["forgotten"] }.map { |id, fields| [[kind, id], Forgetting.names(fields["kept"])] } }

    def change(act, things)
      writes = things.to_h { |key, fields| [key, fields.to_h { |field, value| [field, Write.new(value, facts.over(key, field))] }] }
      Change.new(id: "#{@start}-#{@count += 1}", at: (@clock.call.to_f * 1000).to_i, act:, writes:, by:)
    end

    # Writing a value again settles what two devices don't agree on.
    def settled?(key, field, value) = facts[key][field] == value && facts.others(key, field).empty?
    def undone?(key, field, after) = facts[key][field] == after && facts.others(key, field).empty?
  end
end
