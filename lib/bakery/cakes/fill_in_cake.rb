# frozen_string_literal: true

require_relative "../cake"
require_relative "../common/name_list"
require_relative "../common/telling"

module Bakery
  # Somebody fills in what a cake is like: one that is ordered, or one to show.
  class FillInCake
    # `edit` has the cake in its `order`, and changes that by `change_cake`. The next three are the repositories, and `permission` answers
    # `may_change?`.
    def initialize(edit, orders:, flavors:, showpieces:, permission:)
      @edit = edit
      @orders = orders
      @flavors = flavors
      @showpieces = showpieces
      @permission = permission
    end

    attr_reader :edit

    def may_change? = @permission.may_change?
    def order = edit.order
    def cake = order.cake
    def message = cake.message
    def chosen_flavors = cake.flavors

    # What the cake looks like, an Output::Look, the same with a message that somebody is still typing, and some of its
    # letters alone, in some of an Output::Piece.
    def look = Telling.look(cake)
    def look_saying(message) = Telling.look(cake.with(message:, lettering: cake.lettering.typed(message)))
    def pieces(from, size) = Telling.pieces(cake.lettering.between(from, size))

    # How many tiers a cake can have, and how elaborate the piping can be.
    def tiers = Cake::TIERS
    def piping = Cake::PIPING
    def set_tiers(number) = change(tiers: number.clamp(tiers))
    # The same from a control that goes no farther than `tiers` or `piping` does. Where the cake has more, from
    # a later version of the app, the control stands at its end, and nobody has chosen that before they move it.
    def step_tiers(number) = (set_tiers(number) unless at_the_end?(number, cake.tiers, tiers))
    def step_piping(level) = (change(piping: level) unless at_the_end?(level, cake.piping, piping))

    # The sizes of the tiers as somebody writes them, whether a text says some, and setting
    # them, where it does.
    def sizes = Size.write(cake.sizes)
    def sizes?(text) = text == sizes || !Size.read(text, cake.sizes).nil?
    def set_sizes(text) = Size.read(text, cake.sizes)&.then { |sizes| change(sizes:) }

    # The shapes that a bakery begins with, every other that somebody baked here, and that of the cake. Somebody can choose one of these, or
    # one that it hasn't baked before.
    def shapes = Cake::SHAPES | @orders.shapes | @showpieces.all.map { |idea| idea.cake.shape } | [cake.shape]
    def set_shape(text) = (change(shape: Cake.shape(text, shapes)) unless text.strip.empty?)

    # The flavors that the bakery bakes, and those that the cake has already. A cake needs one,
    # so the last one stays.
    def flavors = NameList.flavors(@flavors) { cake.flavors }
    def set_flavors(names) = (change(flavors: names) if names.any?)
    # Gives the cake a flavor that somebody has just written down, too.
    def add_flavor(id) = @flavors.find(id)&.then { |flavor| set_flavors(cake.flavors | [flavor.name]) }

    # A color in a wider range than icing has gives the nearest one.
    def set_icing(amounts)
      change(icing: nearest(amounts))
    end

    # What somebody types goes on in the look of the letters before it.
    def set_message(text) = change(message: text, lettering: cake.lettering.typed(text))

    # Gives so many letters of the message from a place on another look, in the parts that are given: a
    # `color` as amounts, or nil for that of the message; a `size`; and in `style`, for the name of
    # each style that changes, whether they have it.
    # Letters that a later version of the app made larger or smaller than any here stay so until somebody
    # chooses a size on this side of theirs.
    def paint(from, size, style: {}, **look)
      look[:color] &&= nearest(look[:color])
      chosen = look[:size]
      change(lettering: cake.lettering.painted(from, size) do |one|
        look[:size] = letter_size(chosen, one.size) if chosen
        one.with(**look, style: style.reduce(one.style) { |names, (name, on)| on ? names | [name] : names - [name] })
      end)
    end

    def change(**parts) = edit.change_cake(**parts)

    private

    def at_the_end?(chosen, now, offered) = chosen >= offered.end && now > offered.end

    def letter_size(chosen, now)
      nearest = chosen.clamp(Look::SIZES)
      nearest == chosen || Look::SIZES.cover?(now) || (now > nearest) != (chosen > nearest) ? nearest : now
    end

    def nearest(amounts)
      red, green, blue = amounts.map { |amount| amount.clamp(0.0, 1.0) } #: [Float, Float, Float]
      Color.new(red, green, blue)
    end
  end
end
