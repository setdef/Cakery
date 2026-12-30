# frozen_string_literal: true

# Shows reminders as a device does, with somebody who can be asked, and who can answer one. `clock`
# gives the time, by which each shows.
class FakeNotifications
  # What waits, and what is on the screen, each a RemindStaff::Reminder. `asked` says how often
  # somebody was asked, and `kinds` what each kind can be answered.
  attr_reader :waiting, :shown, :asked
  attr_accessor :kinds, :wishes, :says, :standing

  def initialize(clock, standing: :unasked, wishes: {})
    @clock = clock
    @standing = standing
    @wishes = wishes
    @says = :allowed
    @waiting = []
    @shown = []
    @asked = 0
  end

  def look = yield(standing)

  # The system asks only once.
  def ask
    if standing == :unasked
      @asked += 1
      @standing = says
    end
    yield
  end

  def keep(reminders)
    pass
    @shown &= reminders
    @waiting = reminders.select { |one| one.at > @clock.call }
    yield if block_given?
  end

  # Those whose time has come show, whether or not the app runs.
  def pass
    come, @waiting = waiting.partition { |one| one.at <= @clock.call }
    @shown += come
    self
  end

  def when_answered(&block) = @answered = block
  def when_due(&block) = @due = block

  # Those whose time has come go to the app, since somebody is at work in it.
  def tell_the_app
    come, @waiting = waiting.partition { |one| one.at <= @clock.call }
    come.each { |one| @due.call(one.id) }
  end

  # Somebody answers what shows, which takes it off the screen. Returns whether the app said that it
  # is done.
  def answer(reminder, answer)
    done = false
    @shown -= [reminder]
    @answered.call(reminder.id, answer, -> { done = true })
    done
  end
end
