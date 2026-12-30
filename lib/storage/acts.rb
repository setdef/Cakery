# frozen_string_literal: true

module Bakery
  # The acts of somebody at one screen. Each goes into the book as one change, and can be undone as one there.
  class Acts
    # `history` remembers how to undo what somebody did: `record(act, undo) { |undo| … }` keeps the block, to call when they undo the
    # act, with that `undo` or with one of several acts that were one to them. Without one, nothing undoes an act.
    def initialize(work, history = nil)
      @work = work
      @history = history
    end

    # Calls the block, in which repositories save. Nothing is recorded where that changes nothing. Whoever did it gets nothing back,
    # since the history has what undoes it.
    def act(name, &)
      remember(name, @work.act(name, &))
      nil
    end

    private

    # An undo puts back what the act wrote, and leaves what else happened since. What it
    # records meanwhile does the act again.
    def remember(name, undo) = undo && @history&.record(name, undo) { |all| remember(name, @work.put_back(name, all)) }
  end
end
