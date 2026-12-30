# frozen_string_literal: true

require_relative "output"
require_relative "remind_staff"

module Bakery
  # Somebody looks at what they hear of on this device, and at what they have yet to hear.
  class SeeReminders
    # `staff` is a RemindStaff, and `output` answers _RemindersOutput. The bakery can be `shared`, so that other devices change it too.
    def initialize(staff, output, shared: false)
      @staff = staff
      @output = output
      @shared = shared
    end

    def look
      @output.reminders(Output::Reminders.new(cakes: @staff.hears_of?(:cakes), pickups: @staff.hears_of?(:pickups), minutes: @staff.ahead, possible: @staff.possible?, refused: @staff.refused?, shared: @shared, sample: @staff.sample?))
    end

    # What to tell whoever is at work in the app.
    def look_at_due = @output.due(@staff.due.map { |reminder, order| Output::Due.new(id: reminder.id, order: reminder.order, customer: order.customer.name, title: reminder.title, text: reminder.text, answers: @staff.answers(reminder)) })
    # That the bakery that is open doesn't have an order that somebody chose. They can have `several`.
    def miss(several) = @output.not_here(several)
  end
end
