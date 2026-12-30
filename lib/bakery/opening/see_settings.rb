# frozen_string_literal: true

require_relative "output"
require_relative "set_up_shop"

module Bakery
  # Staff look at how the bakery works.
  class SeeSettings
    # `set_up` is a SetUpShop, `sample` a DeleteSample, and `output` answers _SettingsOutput.
    def initialize(set_up, sample, output)
      @set_up = set_up
      @sample = sample
      @output = output
    end

    def look = @output.settings(Output::Settings.new(name: @set_up.name, sample: @sample.any?, work: numbers(@set_up.work), prices: numbers(@set_up.money), rush: number(:rush)))

    private

    def numbers(names) = names.map { |name| number(name) }

    def number(name)
      limits = @set_up.limits(name)
      Output::Setting.new(name:, number: @set_up.number(name), lowest: limits.begin, highest: limits.end, money: @set_up.money.include?(name))
    end
  end
end
