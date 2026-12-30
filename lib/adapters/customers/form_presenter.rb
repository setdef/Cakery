# frozen_string_literal: true

require_relative "../../bakery/customers/output"
require_relative "../common/forms_presenter"
require_relative "view_models"

module Bakery
  module Presenters
    # Loads a ViewModels::CustomerForm, what somebody puts right of a customer.
    class CustomerFormPresenter
      def initialize(shown)
        @shown = shown
        names = FormsPresenter.new
        shown.title = names.title(:customer, false)
        shown.question = names.question(:customer, false)
        shown.discard = names.discard(:customer, false)
      end

      # An Output::CustomerForm.
      def form(form)
        @shown.name = form.name
        @shown.phone = form.phone
        @shown.complete = form.complete
        @shown.changed = form.changed
      end
    end
  end
end
