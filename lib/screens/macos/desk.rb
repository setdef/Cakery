# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the parts of the office share: the bakery, and the order that somebody has selected,
    # which every room shows.
    class Desk
      # `find` has the bakery look for orders, and `found` is what it found.
      attr_reader :house, :history, :find, :found, :memory

      # `house` is a House, and `history` the UndoHistory that it tells of each act.
      def initialize(house, history, memory)
        @house = house
        @history = history
        @memory = memory
        @find, @found = house.book
        find.look
        @watchers = []
        @late = []
        @here = false
        house.watch do |what|
          find.look if what == :orders
          show_what_was_undone if what == :orders
          tell(what)
        end
      end

      # Whether a room is a part of the book of orders, by its name, and whether an order is among those that somebody looks for.
      def part?(name) = found.parts.key?(name)
      def found?(id) = !found.lines.place_of(id).nil?

      # The bakery that somebody is at work in, as it is now, and its controller.
      def at_work = Looked.at(@at_work ||= house.at_work)
      def work = (@at_work ||= house.at_work).first
      # What bakes now, and what may go in.
      def baking = Looked.at(@baking ||= house.baking)

      # Whether somebody may give a command, by its action, as far as that is up to the bakery's owner.
      def allows?(action) = at_work.may_change || !Menus.presenter.changes?(action)

      # Calls the block after each change to the bakery, and with :selection or :search after
      # one to what somebody looks at. Returns the block, for `forget`.
      def watch(&block) = block.tap { @watchers << block }
      def forget(block) = @watchers.delete(block)

      # As `watch`, for a room. One that doesn't show hears of it only as somebody goes in, so
      # that a change costs what shows it, and not every list there is.
      def watch_from(room, &block)
        missed = [] #: Array[Symbol]
        hear = ->(what) { room.view.window ? block.call(what) : missed |= [what] }
        watch(&hear)
        @late << -> { missed.each(&block).clear if room.view.window }
      end

      # Somebody has gone into a room, which hears of what it missed.
      def catch_up = @late.each(&:call)
      def tell(what) = @watchers.dup.each { |watcher| watcher.call(what) }

      # The id of the selected order, that order with its controller, as it stands, all that somebody asks about it, and its form,
      # `filling` with the controller and the parts of that, as House#form has it, or nil. The one that somebody selected in another room isn't selected here, unless this one has it too.
      def selected = (last_selected if @here)
      def at_hand = selected&.then { |id| house.order(id) }
      def order = Looked.at(at_hand)
      def page = Looked.at(selected&.then { |id| house.order_page(id) })
      def filling = selected&.then { |id| house.form(id) }
      def form = Looked.at(filling)
      # The id of the order that somebody selected last, wherever that was, or nil once it is gone.
      def last_selected = @selected&.then { |id| id if house.there?(id) }

      def select(id)
        here = !id.nil? && !@lists.nil?
        return if id == last_selected && here == @here

        @selected = id
        @here = here
        tell(:selection)
      end

      # Somebody goes into a room. The block says whether an order is there, by its id. Without
      # one, the room has no orders.
      def enter(&lists)
        @lists = lists
        look_again
      end

      # Somebody looks for other orders in the same room. The selected order stays so in a list
      # that a change took it from, since they are at work on it.
      def look_again
        last = last_selected
        here = !last.nil? && @lists&.call(last.to_s) == true
        return if here == @here

        @here = here
        tell(:selection)
      end

      private

      # Selects the order that somebody undid something of, so that they see what became of it.
      def show_what_was_undone
        at_work.changed_order&.then { |id| select(id) } if history.manager.undoing? || history.manager.redoing?
      end
    end

    # One order, for a window of its own, whichever is selected elsewhere.
    # Until `show` says which, the window has none, and nothing there follows the bakery.
    class OneOrder
      attr_reader :id

      def initialize(desk)
        @desk = desk
        @blocks = []
      end

      def house = @desk.house
      def at_hand = id&.then { |known| house.order(known) }
      def order = Looked.at(at_hand)
      def page = Looked.at(id&.then { |known| house.order_page(known) })
      def filling = id&.then { |known| house.form(known) }
      def form = Looked.at(filling)
      def watch(&block) = @blocks << block

      def show(id)
        @id = id
        @blocks.each { |block| @desk.watch(&block).call(:orders) }
      end

      # Once its window has closed, nothing there has to follow the order.
      def close = @blocks.each { |block| @desk.forget(block) }
    end
  end
end
