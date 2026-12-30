# frozen_string_literal: true

require_relative "output"
require_relative "draft_showpiece"
require_relative "../cakes/see_cake_form"

module Bakery
  # Somebody looks at what they fill in of a cake to show.
  class SeeShowpieceForm < SeeCakeForm
    def look = @fill.edit.then { |draft| @output.showpiece(Output::ShowpieceForm.new(cake:, new: draft.new?, name: draft.name, changed: draft.changed?, trouble: draft.trouble)) }
  end
end
