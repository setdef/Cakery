# frozen_string_literal: true

module Bakery
  module ViewModels
    # What the system's search finds of the bakery: what that is called, what it is for, and why nothing is found, whatever somebody
    # chooses, or nil. `possible` is whether the app can have anything found at all, and `on` whether it does. `not_here` is a Notice for whoever chose
    # a result that isn't in the bakery that is open, and `went_on` whether an activity of the system's was one of the search's.
    class SystemSearch < Struct.new(:title, :about, :why_not, :possible, :on, :not_here, :went_on)
    end
  end
end
