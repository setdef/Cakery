# frozen_string_literal: true

require_relative "input"
require_relative "output"
require_relative "../common/output"
require_relative "../flavors"

module Bakery
  # Somebody writes down a flavor: what a tier of it takes, a line for each ingredient, and
  # how it is made. A line can name an ingredient that the pantry lacks, which goes there with
  # the recipe. The book has none of it until they are done, and then it is one act.
  class WriteRecipe
    # `inches` is how wide the round tier is that the amounts are for, or nil when a tier of any
    # size takes the same.
    attr_accessor :name, :contains, :method, :lines, :inches
    attr_reader :id

    # A new flavor, or the one of an id. `flavors` and `ingredients` are the repositories of these, `acts` has each act count as
    # one, and `output` answers _RecipeFormOutput.
    def initialize(id, flavors:, ingredients:, acts:, output:)
      @flavors = flavors
      @ingredients = ingredients
      @acts = acts
      @output = output
      @before = id && flavors.find(id)
      flavor = @before || Flavor.new(id: flavors.next_id)
      @id = flavor.id
      @name = flavor.name
      @contains = flavor.contains
      @method = flavor.method
      @inches = flavor.inches
      @lines = flavor.takes.map { |one, amount| flavor.parts.fetch(one).then { |part| Input::Taken.new(name: part.name, amount:, unit: part.unit) } }
    end

    def new? = @before.nil?

    # Tells `output` how it stands.
    def look
      told = lines.map { |line| Output::RecipeLine.new(line.name, line.amount, line.unit, line.unread, known?(line.name)) }
      @output.recipe(Output::RecipeForm.new(new: new?, name:, inches:, inches_unread: @inches_unread, contains:, steps: method, lines: told, along:, ingredients: names, trouble:))
    end

    # Notes some of its parts: `name`, `contains`, `steps`, or `lines`.
    def change(**parts)
      self.name = parts[:name] if parts.key?(:name)
      self.contains = parts[:contains] if parts.key?(:contains)
      self.steps = parts[:steps] if parts.key?(:steps)
      self.lines = parts[:lines] if parts.key?(:lines)
    end

    # Notes how wide the tier is that the amounts are for. With `unread`, that was a text that is no number.
    def enter_inches(number, unread: nil)
      @inches = number
      @inches_unread = unread
    end

    # The names of what there is in the pantry.
    def names = @ingredients.all.map(&:name)
    # Whether there is an ingredient of a name, and its unit.
    def known?(name) = !ingredient(name).nil?
    def unit_of(name) = ingredient(name)&.unit.to_s

    # Takes another amount of an ingredient, by its name, which adds a line for one that the recipe lacks. No amount takes the
    # line away. With `unread`, that was a text that is no number, and the line says so.
    def take(name, amount, unit = "", unread: nil)
      line = Input::Taken.new(name:, amount: unread ? line_of(name)&.amount : amount, unit: unit.empty? ? unit_of(name) : unit, unread:)
      place = lines.index(line_of(name)) || lines.size
      @lines = [*lines.first(place), *(line if unread || amount.to_f.positive?), *lines.drop(place + 1)]
    end

    # Adds a line, and tells `output` why it is no good, which leaves it out, or nil.
    def add(line)
      trouble = trouble_with(line)
      take(line.name, line.amount, line.unit) unless trouble
      @output.trouble(trouble)
    end

    # Takes the method as a text with a step on each line.
    def steps=(text)
      @method = text.lines.map(&:strip).reject(&:empty?)
    end

    # The ingredient that a name is for, whatever its case, or nil when the pantry has none.
    def ingredient(name) = @ingredients.all.find { |one| one.name.casecmp?(name.strip) } || left(name)

    # The names that the pantry has yet to learn.
    def unknown = written.map { |line| line.name.strip.sub(/\A\p{Ll}/, &:upcase) }.reject { |name| name.empty? || ingredient(name) }.uniq(&:downcase)

    # What the ingredients bring along that somebody can be allergic to.
    def brought = Allergens.in_order(ingredients.flat_map { |one| one.contains.to_a })
    # The ingredients of which nobody has said that.
    def unsaid = [*ingredients.reject(&:contains).map(&:name), *unknown]

    # What the recipe brings along, as whoever writes it should see.
    def along = Output::Brought.new(fresh: unknown, allergens: brought, unsaid:)

    # Why it can't be written down yet, an Output::Trouble, or nil when it can.
    def trouble
      unread = @inches_unread || lines.filter_map(&:unread).first
      return Output::Trouble.new(kind: :unread, about: unread) if unread
      return Output::Trouble.new(kind: :nameless) if name.strip.empty?
      return Output::Trouble.new(kind: :name_taken, about: name.strip) if @flavors.all.any? { |flavor| flavor.id != id && flavor.name.casecmp?(name.strip) }

      written.filter_map { |line| trouble_with(line) }.first
    end

    # Tells `output` the id of the flavor, and returns that.
    def write_down
      fresh = unknown.to_h { |name| [name.downcase, Ingredient.new(id: @ingredients.next_id, name:, unit: unit(name))] }
      takes = written.group_by { |line| (ingredient(line.name) || fresh.fetch(line.name.strip.downcase)).id }.transform_values { |some| some.sum(&:amount) }
      flavor = (@before || Flavor.new(id:)).with(name: name.strip, contains:, method:, takes:, inches: (inches if inches.to_f.positive?))
      @acts.act(new? ? "New Flavor" : "Change of Flavor") do
        fresh.each_value { |one| @ingredients.save(one) }
        @flavors.save(flavor)
      end
      @output.written(id)
      id
    end

    private

    def trouble_with(line)
      return Output::Trouble.new(kind: :unread, about: line.unread) if line.unread
      return Output::Trouble.new(kind: :no_ingredient) if line.name.strip.empty?

      Output::Trouble.new(kind: :no_amount, about: line.name.strip) unless line.amount.to_f.positive?
    end

    def line_of(name) = lines.find { |line| line.name.casecmp?(name.strip) }
    def written = lines.reject(&:blank?)
    def ingredients = written.filter_map { |line| ingredient(line.name) }.uniq
    def unit(name) = written.find { |line| line.name.strip.casecmp?(name) && !line.unit.strip.empty? }&.unit.to_s.strip
    # An ingredient of the recipe can have left the shelves since.
    def left(name) = @before&.parts&.each_value&.find { |one| one.name.casecmp?(name.strip) }
  end
end
