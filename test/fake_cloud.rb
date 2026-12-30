# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "tempfile"

# An iCloud without a network. What it does with a record, an account, and a zone is what
# CloudKit did with them when a trial asked it.
class FakeCloud
  # A record that is there, and the owner's zone with all of them. `log` has each name as
  # often as it changed.
  Account = Struct.new(:records, :log, :room)

  attr_reader :accounts

  def initialize
    @accounts = {}
    @deleted = []
  end

  def account(owner) = @accounts[owner]
  def make(owner) = @accounts[owner] ||= Account.new({}, [], nil)
  # Who was let in goes with it, as CloudKit keeps that in the zone.
  def delete(owner)
    @deleted << owner
    @members&.delete_if { |(whose, _), _| whose == owner }
    @accounts.delete(owner)
  end
  # It says so long afterwards, also to whoever is new, unless there is a zone again.
  def deleted?(owner) = @deleted.include?(owner) && !@accounts.key?(owner)
  # Lets somebody into the bakery of an owner, to :change it or only to :look, or with nil takes
  # them out.
  def let_in(owner, person, may) = (@members ||= {})[[owner, person]] = may
  # Who is in the bakery of an owner, as they see it. One that nobody else is in has nobody.
  def members(owner)
    others = (@members ||= {}).filter_map { |(whose, person), may| [person, Bakery::Sharing::Member.new("", may == :change)] if whose == owner && may }.to_h
    others.empty? ? {} : { "owner" => Bakery::Sharing::Member.new("", true), **others }
  end
  def may(owner, person) = owner == person ? :change : (@members ||= {})[[owner, person]]
  # The text of all that it has, for a test that looks for words.
  def words = @accounts.values.flat_map { |account| account.records.values.map(&:last) }.join

  # Lets a person into the bakeries of others, and out, as Bakery::Invitations does. An invitation
  # has the `owner`, the `name` that it says, and what the person `may` do. A test can have a reason
  # `why` nothing works.
  class Invitations
    Invitation = Struct.new(:owner, :name, :may)

    attr_accessor :why
    # Where each share was that a screen asked for, and what it gets, in an app that has Step.
    attr_reader :places
    attr_accessor :provider

    def initialize(cloud, person)
      @places = []
      @cloud = cloud
      @person = person
    end

    def accept(invitation)
      return yield nil, why if why
      return yield nil, :gone unless @cloud.account(invitation.owner)

      @cloud.let_in(invitation.owner, @person, invitation.may)
      yield Bakery::Membership.new(zone: "Bakery", owner: invitation.owner, me: @person, name: invitation.name, may_change: invitation.may == :change), nil
    end

    def provide(place)
      @places << place
      yield provider || Step::NSItemProvider.new
    end

    def leave(membership)
      @cloud.let_in(membership.owner, @person, nil) unless why
      yield why
    end
  end

  # What one device sees of it. Nothing happens before a test says `run`.
  class Device
    BATCH = 7

    attr_accessor :sharing, :owner, :online
    # Is called at each point where a program can end or something can go wrong.
    attr_accessor :trouble

    # With a `host`, the bakery is that person's, and `owner` is the one at the device.
    def initialize(cloud, owner, host: nil)
      @cloud = cloud
      @owner = owner
      @host = host
      @online = true
      @soon = []
    end

    # Runs until nothing is left to do.
    def run
      loop do
        next @soon.shift.call if @soon.any?
        next fail_to_fetch if !@online && @engine&.dig(:fetch)
        break unless @engine && @online && @owner && work
      end
    end

    def soon(&block) = @soon << block

    def look(names)
      soon do
        yield(if @owner.nil? then :signed_out
              elsif !@online then :unreachable
              else found(names)
              end)
      end
    end

    def open(place)
      cloud, owner, zone, position = place ? Marshal.load(place) : [@cloud.object_id, nil, nil, 0]
      raise "that place is in another iCloud" unless cloud == @cloud.object_id

      @engine = { owner:, zone:, position:, pending: [], make: false, fetch: false, answers: {} }
    end

    def close = @engine = nil
    def fetch = @engine[:fetch] = true
    def make = @engine[:make] = true
    def offer(names) = @engine[:pending] |= names
    def answer(name, text) = @engine[:answers][name] = text

    private

    def host = @host || @owner
    def account = (@cloud.account(host) if @cloud.may(host, @owner))
    def may_change? = @cloud.may(host, @owner) == :change

    def found(names)
      records = account&.records
      Bakery::Sharing::Found.new(owner: @owner, bakery: !records.nil?, deleted: @cloud.deleted?(host), ours: names.any? { |name| records&.key?(name) }, mark: records&.dig(Bakery::Outbox::MARK, 1), may_change: may_change?)
    end

    def tell(...)
      trouble&.call
      sharing.public_send(...)
      trouble&.call
    end

    # Does one thing, or returns nil when there is none.
    def work
      return change_account if @engine[:owner] != @owner
      return make_zone if @engine[:make]
      return bring if @engine[:fetch]

      send_batch if @engine[:pending].any?
    end

    # CloudKit forgets where it was, and what it had to send.
    def change_account
      @engine.merge!(owner: @owner, position: 0, pending: [], make: false)
      tell(:signed_in, @owner)
      true
    end

    def make_zone
      @engine[:make] = false
      @cloud.make(@owner)
      tell(:made)
      true
    end

    def fail_to_fetch
      @engine[:fetch] = false
      tell(:reached, false)
    end

    def bring
      engine = @engine
      account = self.account
      return vanished if account.nil?

      # Nothing says that this zone is another than the one before. It just brings all of it.
      engine.merge!(zone: account.object_id, position: 0) if engine[:zone] != account.object_id
      names = account.log.drop(engine[:position]).first(BATCH)
      engine[:position] += names.size
      engine[:fetch] = false if names.empty?
      deliver(account, names.uniq) if names.any?
      tell(:place, Marshal.dump([@cloud.object_id, *engine.values_at(:owner, :zone, :position)])) if @engine
      tell(:allowed, may_change?) if @host && names.empty? && @engine
      tell(:shared_with, @cloud.members(host)) if names.empty? && @engine
      tell(:fetched) if names.empty? && @engine
      tell(:reached, true) if names.empty? && @engine
      true
    end

    def deliver(account, names)
      there, gone = names.partition { |name| account.records.key?(name) }
      tell(:arrived, there.map { |name| parcel(account, name) }, gone:)
    end

    # CloudKit gives a photo as a file of its own.
    def parcel(account, name)
      kind, content = account.records.fetch(name)
      content = Tempfile.create("photo").tap { |file| file.write(content) && file.close }.path if kind == :photo
      Bakery::Parcel.new(kind, name, content)
    end

    def vanished
      @engine[:fetch] = false
      tell(:removed) if @cloud.deleted?(host) || @host
      true
    end

    def send_batch
      batch = @engine[:pending].shift(BATCH).filter_map { |name| sharing.parcel(name) }
      account = self.account
      sent = {}
      batch.each do |parcel|
        next tell(:refused, parcel.name, :nowhere) if account.nil?

        why, *theirs = refusal(account, parcel)
        why ? tell(:refused, parcel.name, why, *theirs) : sent[parcel.name] = save(account, parcel)
      end
      tell(:sent, sent) if sent.any?
      true
    end

    def refusal(account, parcel)
      return [:forbidden] unless may_change?
      return if parcel.kind == :gone
      return [:full] if account.room && account.records.size >= account.room

      [:taken, account.records.fetch(parcel.name).last] if account.records.key?(parcel.name) && !@engine[:answers].key?(parcel.name)
    end

    def save(account, parcel)
      account.log << parcel.name
      return account.records.delete(parcel.name) && Bakery::Outbox::GONE || Bakery::Outbox::GONE if parcel.kind == :gone

      content = @engine[:answers].delete(parcel.name) || (parcel.kind == :photo ? File.binread(parcel.content) : parcel.content)
      account.records[parcel.name] = [parcel.kind, content]
      parcel.kind == :photo ? Bakery::Outbox::THERE : content
    end
  end

  # The same in an app that has Step and a run loop. What it does, it does in turns of the app's own.
  class OfAnApp < Device
    def soon
      Step.on_main_async do
        yield
        run
      end
    end

    # CloudKit does each of these by itself.
    def fetch = super && soon { nil }
    def offer(names) = super && soon { nil }
  end
end
