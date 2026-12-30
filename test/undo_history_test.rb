# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# The undo manager of both systems, with a use case.
require "minitest/autorun"
require_relative "../lib/main/core"
require_relative "../lib/screens/apple/undo_history"
require_relative "nothing_unheard"
require_relative "order_parts"

class UndoHistoryTest < Minitest::Test
  def setup
    @records = Bakery::Sample.records
    @history = Bakery::UndoHistory.new
    @history.manager.groups_by_event = false
    @editor = OrderParts::OneOrder.new(@records, 1, history: @history)
  end

  # Each event is a group, as in an app that runs.
  def in_an_event
    @history.manager.begin_undo_grouping
    yield
    @history.manager.end_undo_grouping
  end

  def test_what_somebody_did_is_undone_and_done_again
    in_an_event { @editor.change_cake(tiers: 2) }

    assert_equal "Change of Tiers", @history.manager.undo_action_name
    @history.manager.undo

    assert_equal 1, @editor.order.cake.tiers
    @history.manager.redo

    assert_equal 2, @editor.order.cake.tiers
  end

  # Has the pointer pressed, for the press of that number, or not at all.
  def with_press(number)
    @press = number
    yield
    # The undo manager ends its group in the next turn of the run loop.
    Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.01, false)
  end

  def drag_history
    @history = Bakery::UndoHistory.new(press: -> { @press })
    @editor = OrderParts::OneOrder.new(@records, 1, history: @history)
  end

  def icing = @editor.order.cake.icing.red

  # The panel for colors tells of each color that the pointer goes over.
  def test_a_drag_through_the_colors_is_one_step_to_undo
    drag_history
    before = icing
    [0.1, 0.2, 0.3].each { |red| with_press(1) { @editor.change_cake(icing: Bakery::Color.new(red, 0.0, 0.0)) } }
    with_press(2) { @editor.change_cake(icing: Bakery::Color.new(0.4, 0.0, 0.0)) }
    @history.manager.undo

    assert_in_delta 0.3, icing
    @history.manager.undo

    assert_in_delta before, icing
    refute_predicate @history.manager, :can_undo?
    @history.manager.redo

    assert_in_delta 0.3, icing
  end

  # Two keys in a row, or another act in the same press, are each a step.
  def test_what_was_not_one_drag_of_one_act_stays_apart
    drag_history
    2.times { |times| with_press(nil) { @editor.change_cake(tiers: 2 + times) } }
    with_press(3) { @editor.change_cake(tiers: 4) }
    with_press(3) { @editor.change_cake(piping: 4) }

    steps = 0
    (steps += 1) && @history.manager.undo while @history.manager.can_undo?

    assert_equal 4, steps
  end

  # A draft has steps of its own, and goes back to where it was before the drag.
  def test_a_drag_in_an_order_that_somebody_fills_in_is_one_step_too
    drag_history
    draft = OrderParts.draft(@records, history: @history, steps: @history)
    before = draft.order.cake.icing
    [0.1, 0.2].each { |red| with_press(1) { draft.change_cake(icing: Bakery::Color.new(red, 0.0, 0.0)) } }
    @history.manager.undo

    assert_equal before, draft.order.cake.icing
    refute_predicate @history.manager, :can_undo?
  end
end
