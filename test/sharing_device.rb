# frozen_string_literal: true

require_relative "fake_cloud"
require_relative "fake_history"
require_relative "bakery_parts"
require_relative "order_parts"
require_relative "../lib/main/core"

# A device with the app on it.
class SharingDevice
  attr_reader :folder, :sharing, :cloud, :heard, :clock

  # `cloud` is another iCloud, for an app that is signed for another environment.
  def move_to(cloud)
    @cloud = FakeCloud::Device.new(cloud, @cloud.owner)
  end

  def initialize(cloud, path, owner: "ada", guest: nil)
    # A guest is somebody else than the owner of the bakery, with this device.
    @cloud = guest ? FakeCloud::Device.new(cloud, guest, host: owner) : FakeCloud::Device.new(cloud, owner)
    Bakery::Membership.new(zone: "Bakery", owner:, me: guest, name: "Ada’s Bakery", may_change: true).keep_in(path) if guest
    @path = path
    @clock = FakeClock.new(Time.new(2027, 3, 1, 9))
    @heard = []
    open
  end

  def open
    @folder = Bakery::Folder.new(@path, clock: @clock.to_proc)
    @sharing = Bakery::Sharing.new(@folder, @cloud, prepare: -> { BakeryParts.keep_customers(records).call }, named: BakeryParts.name_people(records), clock: @clock.to_proc)
    @sharing.watch { |standing| @heard << standing.kind }
    @sharing.start { |there| @there = there }
  end

  attr_reader :there

  def begin
    run
    BakeryParts.beginning(records).call unless there || sharing.guest? || !BakeryParts.beginning(records).new?
    run
    self
  end

  # The app is quit, or ends by a fault, and somebody opens it again.
  def open_again
    close
    yield if block_given?
    open
  end

  def close
    @cloud.close
    @cloud.instance_variable_get(:@soon).clear
    @folder.close
  end

  def records = @folder.records
  def run = @cloud.run
  def kind = @sharing.standing.kind
  def history = @history ||= FakeHistory.new
  def take_order(name, **parts) = OrderParts.take(records, history:).call(customer: Bakery::Customer.new(name:), **parts, allergy_free: true)
  def edit(id) = OrderParts::OneOrder.new(records, id, history:)
  def names = records.orders.all.map { |order| order.customer.name }.sort
  def ids = records.changes.map(&:id).sort

  # Somebody comes back to it.
  def look
    @sharing.look_again(at_once: true)
    run
  end
end
