# frozen_string_literal: true

module Bakery
  module Controllers
    # Several names that somebody chooses, such as the flavors of a cake, by typing them or from a list.
    class Names
      # `names` answers _ChoosesNames.
      def initialize(names) = @names = names
      # `standing` are the texts that stand in a field, and `typed` is the beginning of a name that somebody types there, or nil.
      def look(standing = [], typed = nil) = @names.look(standing, typed)
      def choose(names) = @names.choose(names)
      # Takes a name to those that are chosen, or lets go of it, or does so with those that stand in a field.
      def toggle(name, among = nil) = among ? @names.toggle(name, among) : @names.toggle(name)
      # Takes the names in a text that somebody typed too.
      def add(text) = @names.add(text)
    end
  end
end
