# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # An order that somebody fills in, for a window of its own, which shows and changes it as
    # it does one in the book. The window has its own undo manager, since a step of a draft
    # is nothing that anybody else would look for in the Edit menu.
    class Drafting
      # `history` has the steps of the draft, and `filling` is what House#draft gives: a controller, its view model, and the parts.
      attr_reader :house, :history, :filling

      # `begun` is what somebody chose already, as House#draft has it.
      def initialize(house, **begun)
        @house = house
        @history = UndoHistory.new(press: -> { Press.now })
        @watchers = []
        begin_with(**begun)
      end

      # Begins another order, in the place of the one before.
      def begin_with(**begun)
        @filling = house.draft(steps: history, **begun)
        @watchers.each { |watcher| controller.watch(&watcher) }
        @watchers.each(&:call)
      end

      def controller = filling.first
      def form = Looked.at(filling)
      # The order as it would be, with its controller, and all that somebody asks about it.
      def at_hand = filling.last.fetch(:order)
      def order = Looked.at(at_hand)
      def page = Looked.at(filling.last.fetch(:page))
      def photo = Looked.at(filling.last.fetch(:photo))

      def watch
        @watchers << -> { yield :orders }
        controller.watch(&@watchers.last)
      end
    end
  end
end
