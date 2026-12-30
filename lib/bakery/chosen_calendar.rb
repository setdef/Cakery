# frozen_string_literal: true

module Bakery
  # The calendar that an owner has the pickups in: whether they are to be in one, or nil where nobody has ever said, the `id` of the
  # owner's last choice, or nil, the ids that it `replaced`, and whether the app `made` that calendar. Which calendar it is stays out of
  # the bakery, since guests get what the bakery has.
  ChosenCalendar = Data.define(:on, :id, :replaced, :made)

  class ChosenCalendar
    NONE = [] #: Array[String]
    NONE.freeze

    def initialize(on: nil, id: nil, replaced: NONE, made: false) = super

    # The same once the owner chose another, which has another id.
    def moved(id, made:) = with(on: true, id:, replaced: [*replaced, *self.id], made:)
    def turned_off = with(on: false)
  end
end
