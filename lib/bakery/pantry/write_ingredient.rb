# frozen_string_literal: true

require_relative "input"
require_relative "output"
require_relative "../common/output"
require_relative "../allergens"
require_relative "../ingredient"

module Bakery
  # Somebody writes down an ingredient: its unit, its shelf, what it comes in, and what people
  # can be allergic to in it. The book has none of it until they are done, and then it is one act.
  class WriteIngredient
    attr_accessor :name, :unit, :place, :room, :packages
    # What people can be allergic to in it, and whether somebody says that there is nothing.
    attr_reader :contains, :harmless
    attr_reader :id

    # A new one, or the one of an id. `ingredients` and `flavors` are the repositories of these, `acts` has each act count as one,
    # and `output` answers _IngredientOutput.
    def initialize(id, ingredients:, flavors:, acts:, output:)
      @ingredients = ingredients
      @flavors = flavors
      @acts = acts
      @output = output
      @before = id && ingredients.find(id)
      ingredient = @before || Ingredient.new(id: ingredients.next_id)
      @id = ingredient.id
      @name = ingredient.name
      @unit = ingredient.unit
      @place = ingredient.place.join(", ")
      @room = ingredient.room
      @contains = ingredient.contains.to_a
      @harmless = ingredient.contains == []
      @packages = ingredient.packages.map { |package| Input::Held.new(one: package.one, several: package.several, holds: package.holds) }
    end

    def new? = @before.nil?

    # Tells `output` how it stands.
    def look
      lines = packages.map { |line| Output::PackageLine.new(line.one, line.several, line.holds, line.unread) }
      @output.ingredient(Output::IngredientForm.new(new: new?, name:, unit:, place:, room:, room_unread: @room_unread, contains:, harmless:, packages: lines, trouble:, droppable: !new? && !needed?))
    end

    # Notes some of its parts: `name`, `unit`, `place`, `contains`, `harmless`, or `packages`.
    def change(**parts)
      self.name = parts[:name] if parts.key?(:name)
      self.unit = parts[:unit] if parts.key?(:unit)
      self.place = parts[:place] if parts.key?(:place)
      self.contains = parts[:contains] if parts.key?(:contains)
      self.harmless = parts[:harmless] if parts.key?(:harmless)
      self.packages = parts[:packages] if parts.key?(:packages)
    end

    # Notes how much there is room for. With `unread`, that was a text that is no number.
    def enter_room(number, unread: nil)
      @room = number
      @room_unread = unread
    end

    # Whoever names something no longer says that there is nothing, and the other way round.
    def contains=(names)
      @contains = names
      @harmless = false if names.any?
    end

    def harmless=(harmless)
      @harmless = harmless
      @contains = [] if harmless
    end

    # Whether a flavor needs it, so that it stays on the shelves.
    def needed? = @flavors.all.any? { |flavor| flavor.takes.key?(id) }

    # Puts a package at a place among them, or after them all, and tells `output` why it is no good, which leaves it out, or nil.
    def put_package(line, place = nil)
      place ||= packages.size
      trouble = trouble_with(line)
      @packages = [*packages.first(place), line, *packages.drop(place + 1)] unless trouble
      @output.trouble(trouble)
    end

    # Takes the one at a place away.
    def remove_package(place) = @packages = packages.reject.with_index { |_, at| at == place }

    # Why it can't be written down yet, an Output::Trouble, or nil when it can.
    def trouble
      unread = @room_unread || packages.filter_map(&:unread).first
      return Output::Trouble.new(kind: :unread, about: unread) if unread
      return Output::Trouble.new(kind: :nameless) if name.strip.empty?
      return Output::Trouble.new(kind: :no_room) unless room.to_f.positive?

      packages.reject(&:blank?).filter_map { |line| trouble_with(line) }.first
    end

    # Tells `output` its id, and returns that.
    def write_down
      parts = { name: name.strip, unit: unit.strip, place: Ingredient.place_in(place), room:, contains: Allergens.said(contains, nothing: harmless),
                packages: packages.reject(&:blank?).map { |line| package(line) } }
      ingredient = (@before || Ingredient.new(id:)).with(**parts)
      @acts.act(new? ? "New Ingredient" : "Change of Ingredient") { @ingredients.save(ingredient) }
      @output.written(id)
      id
    end

    # Takes it off the shelves for good.
    def drop
      raise ArgumentError, "a flavor needs it" if needed?

      @acts.act("Drop Ingredient") { @ingredients.remove(id) }
    end

    private

    def trouble_with(line)
      return Output::Trouble.new(kind: :unread, about: line.unread) if line.unread

      Output::Trouble.new(kind: :no_package) if line.one.strip.empty? || !line.holds.to_f.positive?
    end

    # With what a later version of the app says of the one that has this name.
    def package(line)
      name = line.one.strip
      Package.of(name, line.several.strip, line.holds, @before&.packages&.find { |one| one.one == name }&.more || Package::NOTHING)
    end
  end
end
