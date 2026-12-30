# frozen_string_literal: true

module Bakery
  # Somebody who works at the bakery: what the others call them, or an empty name when nobody
  # knows it, and whether they are the one at this device.
  Person = Data.define(:id, :name, :here)

  class Person
    # Whether the bakery is theirs.
    def owner = id == People::OWNER
  end

  # Who works at the bakery, by the ids that their changes have (Change#by). Somebody who has
  # left is still among them, since what they did stays.
  class People
    # The id of the bakery's owner, whose changes have none.
    OWNER = "owner"

    # `names` has what people are called, by their ids. `me` is the id of the person at this
    # device, or nil, and `active` has the ids of all who did something here.
    def initialize(names, me, active = [])
      @active = active
      @names = names
      @me = me || OWNER
    end

    # Whether anybody but the owner was ever here. Until then, nobody has to hear who did what.
    def several? = @me != OWNER || [*@names.keys, *@active].any? { |id| id != OWNER }

    # The one at this device.
    def me = self[@me]

    # The Person of an id, or the owner for nil.
    def [](id) = Person.new(id: id || OWNER, name: @names.fetch(id || OWNER, ""), here: (id || OWNER) == @me)
  end
end
