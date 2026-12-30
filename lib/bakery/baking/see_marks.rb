# frozen_string_literal: true

require_relative "output"
require_relative "../diary"

module Bakery
  # Somebody goes through a calendar, with a mark at each day that has orders. Years of orders have thousands of days, and an act changes a
  # day or two, so this remembers the marks of the last time.
  class SeeMarks
    # `orders` and `settings` are the repositories, and `output` answers `marks` with an Output::Marks.
    def initialize(orders:, settings:, output:)
      @orders = orders
      @settings = settings
      @output = output
      @full = {}
    end

    def look
      changed = [] #: Array[Date]
      changed = look_again unless @version == @orders.version
      @output.marks(Output::Marks.new(full: @full, changed:))
    end

    private

    # Gives the days that have another mark.
    def look_again
      before = @full
      @version = @orders.version
      @full = Diary.new(@orders.schedule, @settings.working_day).days.to_h { |day| [day.date, day.full?] }
      (@full.keys | before.keys).reject { |date| @full[date] == before[date] }
    end
  end
end
