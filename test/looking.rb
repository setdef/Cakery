# frozen_string_literal: true

# What a screen has is a controller and a view model. This has somebody look, as the screen does, and gives the view model.
module Looking
  def self.at(screen, *what)
    controller, shown = screen
    controller.look(*what)
    shown
  end
end
