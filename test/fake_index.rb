# frozen_string_literal: true

# The system's search, standing in. It keeps what it is given, and answers in a later turn, which
# `run` takes. No test puts anything into a real search.
class FakeIndex
  attr_reader :items, :batches
  # What it says no to from now on, such as :change, and whether it can't be asked at all.
  attr_writer :refuses

  def initialize
    @items = {}
    @token = nil
    @turns = []
    @batches = 0
    @refuses = []
  end

  def later(&block) = @turns << block

  # Takes turns until there are none left.
  def run
    1000.times do
      return if @turns.empty?

      @turns.shift.call
    end
    raise "it goes on and on"
  end

  def turns = @turns.size
  # Takes one turn, and returns 1.
  def turn = @turns.shift.call.then { 1 }
  def token = yield(@token, !@refuses.include?(:token))

  def change(add, gone, token)
    return later { yield false } if @refuses.include?(:change)

    @batches += 1
    add.each { |identifier, domain, entry| @items[identifier] = [domain, entry] }
    gone.each { |identifier| @items.delete(identifier) }
    @token = token
    later { yield true }
  end

  def own(identifier) = identifier
  # As the real one reads it, for a test that has an activity of the system's.
  def read(activity) = Bakery::Spotlight.instance_method(:read).bind_call(Bakery::Spotlight.allocate, activity)

  def drop(domains)
    @items.delete_if { |_, (domain, _)| domains.include?(domain) }
    later { yield true }
  end

  # The domains that the last `clear` was told of.
  attr_reader :cleared

  def clear(domains)
    @cleared = domains
    @items.clear
    @token = nil
    later { yield true }
  end

  def when_lost(&block) = @lost = block
  # The device throws all of it away.
  def lose = @items.clear.then { @token = nil }
  # It asks for some again, or with nil for all.
  def ask_again(identifiers, &done) = @lost.call(identifiers, done || -> {})

  # The titles of what is there.
  def titles = @items.values.map { |_, entry| entry.title }.sort
end

# What the app has put there, as a file would keep it.
class FakeRecord
  # How often something was added, and how often that waited for the drive.
  attr_reader :writes, :durable
  # Whether the disk takes nothing.
  attr_writer :full

  def initialize
    @lines = []
    @writes = 0
    @durable = 0
  end

  def read = @lines.dup
  def steps = @lines.flat_map { |line| JSON.parse(line) }
  def damage = @lines << "{\n"

  def append(steps, durable:)
    return false if @full

    @writes += 1
    @durable += 1 if durable
    @lines << JSON.generate(steps)
    true
  end

  def rewrite(steps)
    @lines = []
    append(steps, durable: true)
  end
end
