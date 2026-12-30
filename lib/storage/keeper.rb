# frozen_string_literal: true

require_relative "folder"
require_relative "sharing"

module Bakery
  # Keeps the bakery of this device in a folder, for OpenBakery.
  class Keeper
    attr_reader :path

    # `cloud` is the way to share, or nil.
    def initialize(path, cloud: nil)
      @path = path
      @cloud = cloud
    end

    # What the folder is called, in the one that this has, with all that went out of use.
    def aside = Folder::ASIDE

    # The Records of the bakery. This opens the folder the first time. Raises a CannotOpen when it can't.
    def records = (@folder || quickly { (@folder = Folder.new(path)).tap(&:records) }).records
    # What shares it, or nil. `prepare` is called before changes leave, and `named` with what the
    # people in the bakery are called.
    def sharing(prepare, named)
      folder = @folder
      cloud = @cloud
      Sharing.new(folder, cloud, prepare:, named:) if folder && cloud
    end

    # Whether all of it may be copied, which is up to its owner.
    def copyable? = Membership.in(path).nil?
    def takes_long? = Folder.takes_long?(path)
    # Does a little of what lets it open quickly the next time. Returns whether there is more to do.
    def prepare = @folder&.prepare || false

    # Forgets a customer for good, by their id, with their orders.
    def forget(act, customer, orders) = @folder&.forget(act, [["customer", customer], *orders.map { |order| ["order", order] }])

    # The LongWork of each kind of copy. The bakery stays open meanwhile.
    def copy_to(path) = open_folder.copy_to(path)
    def lockable? = LockedCopy.possible?
    def locked?(copy) = LockedCopy.here?(copy)
    def lock_copy(path, password) = open_folder.lock_copy(path, password)

    # The LongWork of bringing one back, which closes the folder at its end, after the block.
    def bring_back(copy, password)
      Folder.bring_back(copy, path, password) do
        yield
        close
      end
    end

    # Each of these closes the folder first, since nothing may have it open meanwhile.
    def go_on_without_damage = close { Folder.go_on_without_damage(path) }
    def begin_anew = close { Folder.begin_anew(path) }

    def close
      @folder&.close
      @folder = nil
      yield if block_given?
    end

    private

    def open_folder = @folder || raise(NotKept, :not_open)

    # Runs the block without collecting garbage, unless it is about to read years of changes, whose
    # garbage takes hundreds of megabytes. Nearly all that is made as a bakery opens from a
    # Checkpoint stays, and Ruby would look at it 20 times, for a fourth of the time that it takes.
    # The app can have turned the collections off for more than this.
    def quickly
      off = takes_long? ? GC.enable : GC.disable
      yield
    ensure
      off ? GC.disable : GC.enable
    end
  end
end
