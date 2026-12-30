# frozen_string_literal: true

require_relative "../allergens"
require_relative "../diary"
require_relative "output"
require_relative "../common/telling"
require_relative "other_version"

module Bakery
  # Finds out what somebody should know before they promise a cake, as Output has it. The order needn't
  # be in the book yet.
  class Cautions
    # The first three are the repositories. `staff` answers `people`, `photos` answers `damaged?`, and `clock` answers `now`.
    def initialize(orders:, customers:, settings:, staff:, photos:, clock:)
      @orders = orders
      @customers = customers
      @settings = settings
      @staff = staff
      @photos = photos
      @clock = clock
    end

    def of(order)
      others = others(order)
      return others if order.canceled || order.stage == Stage::HANDED_OVER

      # Whoever has yet to bake or to hand over the cake has to know the rest, too.
      [*others, photo(order), baked(order), anew(order), namesake(order.customer), allergy(order), doubt(order), recipe(order), crowding(order), gone_by(order)].compact
    end

    # That somebody has yet to bake the cake again, or nil.
    def anew(order) = (Output::Caution.new(:bake_anew) if order.to_bake_anew?)

    # What somebody has to settle about allergies before the cake is baked, or goes out of the door.
    def allergies(order) = order.asked? ? [allergy(order), doubt(order)].compact : [Output::Caution.new(:unasked)]

    private

    # What somebody wrote on another device at the same time, which doesn't count.
    def others(order)
      return [] unless order.id

      @orders.disagreements(order).flat_map { |field, values| values.map { |value, writer| disagreement(order, field, value, writer) } }.compact.uniq
    end

    # Two people who put one cake into the oven at once mean the same.
    def disagreement(order, field, value, writer) = (OtherVersion.of(who_wrote(writer), field, value) unless field == "work" && value == order.stage.name)

    # An owner who works alone knows who it was.
    def who_wrote(writer)
      people = @staff.people
      Telling.worker(people[writer]) if people.several?
    end

    def photo(order) = (Output::Caution.new(:photo_damaged) if order.photo&.then { |name| @photos.damaged?(name) })

    # Somebody baked the cake while somebody else changed it.
    def baked(order) = (Output::Caution.new(:baked_otherwise) if order.baked_otherwise?)

    def namesake(customer)
      other = @customers.called(customer.name).find { |one| one.id != customer.id }
      Output::Namesake.new(customer.name, other.phone) if other
    end

    def allergy(order) = (Output::Allergy.new(order.customer.name, order.dangers, found(order)) unless order.dangers.empty?)

    # What the cake contains that the customer means, in the words of the recipes.
    def found(order) = order.cake.contains.select { |one| order.dangers.any? { |allergy| Allergens.match?(allergy, one) } }

    # Nobody is told that a cake is safe for them while nobody has said what is in it.
    def doubt(order) = (Output::Doubt.new(order.customer.name, order.doubts, order.cake.unsaid) unless order.doubts.empty?)

    # The pantry can't count what nobody has written down.
    def recipe(order)
      missing = order.cake.recipes.select { |flavor| flavor.takes.empty? }.map(&:name)
      Output::NoRecipe.new(missing) if order.to_bake? && missing.any?
    end

    # Somebody can write down later what was ordered, or mean another day.
    def gone_by(order) = (Output::GoneBy.new(order.pickup) if order.id.nil? && order.pickup < @clock.now)

    def crowding(order)
      day = Diary.new(@orders.schedule, @settings.working_day).day_with(order)
      Output::Crowding.new(order.date, day.room, -day.tiers_left) if day.full?
    end
  end
end
