# frozen_string_literal: true

# Undoes as an undo manager does: what is recorded meanwhile does the act again.
class FakeHistory
  attr_reader :acts

  def initialize = @acts = []
  def record(act, undo = nil, &back) = acts << [act, -> { back.call(undo) }]
  def undo = acts.pop.last.call
  def clear = acts.clear
end

# A clock that goes on when a test says so.
class FakeClock
  def initialize(time) = @time = time
  def call = @time
  def pass(minutes) = @time += minutes * 60
  def to_proc = -> { call }
end
