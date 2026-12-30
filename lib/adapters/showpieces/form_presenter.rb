# frozen_string_literal: true

require_relative "../../bakery/showpieces/output"
require_relative "../cakes/form_presenter"
require_relative "../common/forms_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::ShowpieceForm, what somebody fills in of a cake to show.
    class ShowpieceFormPresenter < CakeFormPresenter
      # An Output::ShowpieceForm.
      def showpiece(form)
        cake(form.cake)
        names = FormsPresenter.new
        @shown.new = form.new
        @shown.title = names.title(:showpiece, form.new)
        @shown.done = names.done(:showpiece, form.new)
        @shown.question = names.question(:showpiece, form.new)
        @shown.discard = names.discard(:showpiece, form.new)
        @shown.name = form.name
        @shown.changed = form.changed
        @shown.trouble = names.trouble(form.trouble)
        @shown.complete = form.trouble.nil?
      end

      def written(id)
        @shown.written = id
      end
    end
  end
end
