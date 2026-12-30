# frozen_string_literal: true

require_relative "../../bakery/orders/output"
require_relative "../common/forms_presenter"
require_relative "cautions_presenter"
require_relative "form_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::Draft, an order that somebody fills in before the book has it.
    class DraftPresenter < OrderFormPresenter
      def initialize(shown)
        super
        shown.waits = "The order waits for you to read this. Choose %s again to go on."
      end

      # An Output::Draft.
      def draft(draft)
        order_form(draft.form)
        lacks = lacks(draft)
        @shown.new = draft.new
        @shown.lacks = lacks
        @shown.complete = lacks.empty?
        @shown.changed = draft.changed
        @shown.warnings = draft.cautions.map { |caution| CautionsPresenter.new.present(caution) }
        @shown.anew = draft.anew && CautionsPresenter.new.present(draft.anew)
        @shown.about_losing = draft.named ? "If you don’t take it, what you filled in is lost." : "It still needs a customer’s name. If you discard it, what you filled in is lost."
        names(draft.new)
      end

      def written(id)
        @shown.written = id
      end

      private

      def lacks(draft)
        return "Needs a name" unless draft.named

        draft.coming ? "Waiting for the photo" : ""
      end

      def names(new)
        names = FormsPresenter.new
        @shown.title = names.title(:order, new)
        @shown.question = names.question(:order, new)
        @shown.discard = names.discard(:order, new)
      end
    end
  end
end
