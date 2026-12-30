# frozen_string_literal: true

module Bakery
  # A cake at the size that a view has for it. Only the view knows that size, and a presenter works out what follows from it.
  module DrawnCake
    class << self
      # Answers `call` with what presents a cake: how large it is, and a CakeDrawing of it.
      attr_writer :presenting

      def of(cake) = @presenting.call(cake)
    end
  end
end
