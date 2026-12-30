# frozen_string_literal: true

require_relative "../lib/main/core"

# What the use cases give, in the words that somebody reads.
module Worded
  # Each of an order's cautions, or of what else answers `warnings`.
  def warnings_of(edit) = cautions(edit.warnings)
  def cautions(cautions) = cautions.map { |caution| caution && Bakery::Presenters::CautionsPresenter.new.present(caution) }
  def hindrance_of(edit) = Bakery::Presenters::TroublesPresenter.new.hindrance(edit.hindrance)
  # What a screen says of an error.
  def reason_of(error) = Bakery::Presenters::ReasonsPresenter.new.words(Bakery::TellingReasons.of(error))
  def trouble_of(form) = Bakery::Presenters::TroublesPresenter.new.trouble(form.trouble)
end
