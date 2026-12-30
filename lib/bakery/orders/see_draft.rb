# frozen_string_literal: true

require_relative "see_order_form"

module Bakery
  # Somebody looks at an order that they fill in, which the book has nothing of until they are done.
  class SeeDraft < SeeOrderForm
    # What somebody should know before they write it down comes with it, and what costs a cake that is baked already by itself.
    def look
      draft = @fill.edit
      coming = !@fill.photo_on_its_way.nil?
      anew = draft.anew
      @output.draft(Output::Draft.new(form:, new: draft.new?, named: draft.complete?, coming:, changed: draft.changed? || coming, cautions: draft.warnings - [anew], anew:))
    end
  end
end
