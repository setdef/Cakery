# frozen_string_literal: true

require "delegate"
require_relative "looking"

# Opens a bakery as a screen does: it tells the controller, and gives what the view model has then.
class Opened < SimpleDelegator
  # Of a Bakery::Opening, which gets whatever else somebody asks.
  def initialize(opening)
    super
    @controller, @shown = opening.door
  end

  def open = after(:question) { @controller.open }
  def answer(choice) = after(:question) { @controller.answer(choice) }
  def begin_with(choice) = after(:question) { @controller.begin_with(choice) }
  def fault(error) = after(:question) { @controller.fault(error) }
  def welcome(text) = after(:question) { @controller.welcome(text) }
  def prepare = after(:more_to_prepare) { @controller.prepare }
  def word = after(:word) { @controller.hear }
  def before_leaving = after(:leaving) { @controller.about_to_leave }
  def before_bringing_back(path) = after(:bringing_back) { @controller.about_to_bring_back(path) }
  def ask_password(path) = after(:password_wanted) { @controller.ask_password(path) }
  def copy_name(date) = after(:copy_name) { @controller.name_copies(date) }
  def locked_copy_name(date) = after(:locked_name) { @controller.name_copies(date) }

  %i[meanwhile places place copyable lockable opens_locked].each { |what| define_method(what) { now.public_send(what) } }
  def open? = now.open

  # The block gets why somebody isn't in it, or still is, or nil.
  def accept(invitation) = @controller.accept(invitation) { yield @shown.refusal }
  def leave = @controller.leave { yield @shown.refusal }
  def go_to(id) = @controller.go_to(id).then { nil }
  def when_ended(&) = @controller.when_ended(&)

  def copy_to(path) = CopySeen.new(__getobj__.copy_to(path))
  def bring_back(path, password = nil) = CopySeen.new(__getobj__.bring_back(path, password))
  def fetch(path) = __getobj__.fetch(path)&.then { |copy| CopySeen.new(copy) }

  private

  def now = Looking.at([@controller, @shown])

  def after(what)
    yield
    @shown.public_send(what)
  end
end

# A copy that is on its way, as a screen sees it.
class CopySeen
  # Its controller and its view model.
  def initialize(copy)
    @controller, @shown = copy
  end

  # Each does some of it, and gives whether there is more.
  def begin = @controller.begin.then { @shown.more }
  def go_on = @controller.go_on.then { @shown.more }
  def stop = @controller.stop

  %i[title done words trouble wrong_password].each { |what| define_method(what) { Looking.at([@controller, @shown]).public_send(what) } }
end
