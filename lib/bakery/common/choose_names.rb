# frozen_string_literal: true

require_relative "output"
require_relative "name_list"

module Bakery
  # Somebody chooses some names, such as the flavors of a cake, by typing them or from a list.
  class ChooseNames
    # `list` is a NameList, `chosen` gives the names that are chosen now, and the block takes others. `output` answers _NamesOutput.
    def initialize(list, chosen, output, &choose)
      @list = list
      @chosen = chosen
      @output = output
      @choose = choose
    end

    # `standing` are the texts that stand in a field, and `typed` is the beginning of a name that somebody types there, or nil.
    def look(standing = [], typed = nil)
      chosen = @chosen.call
      @output.names(Output::Names.new(all: @list.all | chosen, chosen:, standing: @list.read(*standing), strange: @list.strange(*standing), completing: typed ? @list.completing(typed) : []))
    end

    def choose(names) = @choose.call(names)
    # Takes a name to some others, or lets go of it.
    def toggle(name, among = @chosen.call) = choose(@list.toggle(among, name))
    # Takes the names in a text that somebody typed too.
    def add(text) = choose(@chosen.call | @list.read(text))
  end
end
