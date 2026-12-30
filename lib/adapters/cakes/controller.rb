# frozen_string_literal: true

module Bakery
  module Controllers
    # What a cake is like, as somebody fills it in. What they enter counts at once, as far as it makes sense.
    class CakeForm
      # `see` answers _SeesCakeForm, and `fill` _FillsInCake.
      def initialize(see, fill)
        @see = see
        @fill = fill
      end

      def look = @see.look
      # The same with a message that somebody is still typing.
      def look_saying(message) = @see.look_saying(message)
      def check_sizes(text) = @see.check_sizes(text)

      def tiers(number) = @fill.set_tiers(number)
      # Takes one more or one less, from a stepper that goes from 1 to the most.
      def step_tiers(number) = @fill.step_tiers(number)
      # The sizes in inches, from the top, as a text such as "6, 9" or "9 x 13".
      def sizes(text) = @fill.set_sizes(text)
      def shape(text) = @fill.set_shape(text)
      def add_flavor(id) = @fill.add_flavor(id)
      # Colors it by the amounts of red, green, and blue.
      def icing(amounts) = @fill.set_icing(amounts)
      def message(text) = @fill.set_message(text.strip)
      def font(name) = @fill.change(font: name)
      def piping(level) = @fill.step_piping(level)

      # In the next four, `from` and `size` say which letters of the message are meant, in UTF-16 units,
      # as the range of a text view on either device has them. The use cases count Ruby's characters.

      def look_at_letters(from, size) = @see.look_at_letters(place(from), length(from, size))
      # Gives letters a color, by its amounts of red, green, and blue, or with nil the one of the rest.
      def color_letters(from, size, amounts) = @fill.paint(place(from), length(from, size), color: amounts)
      # Makes them so many times as large as the rest.
      def size_letters(from, size, times) = @fill.paint(place(from), length(from, size), size: times)
      # Has them in a style, "bold", "italic", or "underline", or takes it off.
      def style_letters(from, size, name, on) = @fill.paint(place(from), length(from, size), style: { name => on })

      private

      # How many of Ruby's characters come before a place in UTF-16 units, and how many there are from one on.
      def place(units) = @fill.message.encode(Encoding::UTF_16LE).byteslice(0, units * 2).to_s.size
      def length(from, size) = place(from + size) - place(from)
    end
  end
end
