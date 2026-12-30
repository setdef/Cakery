# frozen_string_literal: true

require_relative "around"
require_relative "house"
require_relative "../adapters/opening/controller"
require_relative "../adapters/opening/presenter"
require_relative "../bakery/opening/see_opening"

module Bakery
  # The bakery of this device, from before it is open. An app has one for as long as it runs, and it puts together what the app's
  # screens are handed then.
  class Opening
    # The controller of the opening, and its view model, which are the same for every screen.
    attr_reader :door

    # `bakery` is an OpenBakery. With `reachable`, its owner can get at where it is kept, as in
    # a Mac's Finder, and hears of the place. `presenters` are those of the app, such as Presenters::Mac.
    def initialize(bakery, presenters:, reachable: false)
      @bakery = bakery
      @presenters = presenters
      shown = ViewModels::Opening.new
      @door = [Controllers::Opening.new(SeeOpening.new(bakery, Presenters::OpeningPresenter.new(shown, presenters.sharing, presenters.people), reachable:), bakery), shown]
    end

    # Each of these gives a controller and its view model. This is how the bakery is shared, once it is open, and who works there. Both are
    # nil before that.
    def sharing = @bakery.share&.then { |share| Around.sharing(share, @presenters) }
    def people = @bakery.share&.then { |share| Around.people(work_together(share), @presenters) }

    # What this device reminds somebody of, and what the system's search finds, also before a bakery is open.
    def reminders = Around.reminders(@bakery.reminders, links: @presenters.links)
    def search = Around.search(@bakery.search)

    # The House, for the screens of one opening. `history` remembers how to undo what somebody
    # does there. The block hears of each change that couldn't be kept, as a Notice.
    def house(history)
      share = @bakery.share or raise ArgumentError, "open the bakery first"
      controller, shown = door
      controller.when_not_kept { shown.not_kept&.then { |notice| yield notice } }
      House.new(@bakery.records, history:, presenters: @presenters, keeper: @bakery.keeper, share:, reminders: @bakery.reminders, photos: @bakery.photos, pickups: @bakery.pickups, search: @bakery.search)
    end

    # Makes a copy at a path. What somebody fills in for one with a password has a third thing, which locks one at a path the same way.
    def copy_to(path) = Around.copy(@bakery.copy_to(path), :copying)
    def new_password = Around.new_password(@bakery)

    # Gets a copy in one file that has yet to come from iCloud, or gives nil when
    # there is nothing to wait for. Do this before you ask for its password.
    def fetch(path) = @bakery.fetch(path)&.then { |work| Around.copy(work, :fetching) }

    # Brings back the copy at a path, with its password if it has one. Until the copy takes its place, the bakery stays open. Once there is no
    # more to do, `open` it again unless it is open still.
    def bring_back(path, password = nil) = Around.copy(@bakery.bring_back(path, password), :bringing_back, locked: !password.nil?)

    private

    def work_together(share)
      records = @bakery.records
      WorkTogether.new(staff: records.staff, settings: records.settings, names: NamePeople.new(staff: records.staff, acts: records.acts), share:, membership: @bakery.membership)
    end
  end
end
