# frozen_string_literal: true

require_relative "../cakes/view_models"

module Bakery
  module ViewModels
    # An order in a list, with a text for each column, and `summary`, all that a row with no columns has under the
    # name. `as_text` is the order for another app, as somebody copies it or drags it there.
    class OrderRow < Data.define(:id, :customer, :time, :pickup, :cake, :stage, :price, :paid, :summary, :as_text, :look)
      def paid? = paid
    end

    # The orders that somebody looks for, for a table: a Badge for each part of the book, with how many orders are in it, an OrderRow for
    # each order that is found, what they come to, what somebody can type to find one, the columns that sort them, the names of the
    # stages, for a rule, and what to say in the place of none, or nil.
    class OrderBook < Struct.new(:parts, :lines, :total, :hint, :sorts, :stages, :nothing)
    end

    # The same for a list: the parts of the book, the `part` that somebody looks in, each OrderRow by its day, a note for whoever sees
    # only the first of them, what somebody can type, the flavors that begin as they typed, and what to say in the place of none, or nil.
    class OrderSearch < Struct.new(:parts, :part, :days, :note, :hint, :completing, :nothing)
    end

    # An OrderRow for each order that somebody comes for next.
    class NextPickups < Struct.new(:lines)
    end

    # What there is at a place in the orders of years: a step to go on by, its words, and at an order, the id of that, or nil.
    class DateLine < Data.define(:step, :words, :order)
    end

    # That place: a DateLine for each step from there, and what to say in the place of none, or nil.
    class DatesColumn < Struct.new(:lines, :nothing)
    end

    # A line of a text to print. One that ends with the message of a cake has the `cake`, whose
    # `pieces` say how that looks.
    class PrintedLine < Data.define(:text, :cake)
      def initialize(text:, cake: nil) = super

      # The line of a cake's message, or none for a cake without one.
      def self.of_message(before, cake) = cake.message.empty? ? [] : [new("#{before}#{cake.message}", cake)]
      # Such lines as one text, to send or to save.
      def self.text(lines) = lines.map { |line| "#{line.text}\n" }.join
    end

    # An order that somebody has before them. `line` is its OrderRow. `state` says how it stands, and when somebody comes for it, and
    # `payment` what it costs, and what is owed for that. `heading` is for the top of a form. `act` moves it on, or is nil at its
    # end, `short_act` is that for a row of a list, `hindrance` says why that isn't possible now, or is nil, and `next_step` one of
    # these, as a menu says it. `open` is whether there is money to take or to give back, `gives_back` which of these it is, `settling`
    # that in words, and `owed` how much, in dollars. `refusal` says why an amount that somebody entered didn't count, or is nil.
    # `answers` has what somebody can say of its cake in the oven, or of one that the clock says is done, on a button by each answer.
    class Order < Struct.new(:id, :line, :customer, :label, :state, :payment, :heading, :taken, :goes_on, :may_change, :canceled, :paid, :act, :short_act, :hindrance, :next_step, :payable, :paid_act, :cancel_act, :open, :gives_back, :settling, :owed, :owed_words, :refusal, :answers)
    end

    # All that somebody at the counter asks about it: the Order as it stands `now`, what somebody should know before they promise the cake,
    # texts by their captions, by the title of the part that they are in, who took it, or nothing while only its owner has worked at the
    # bakery, and a BillLine for each line of what it costs, what was paid, and what is left.
    class OrderPage < Struct.new(:now, :warnings, :facts, :taken_by, :bill)
    end

    # A CalendarEntry for its pickup, or nil, and why there is none where somebody would expect one, or nil.
    class PickupEvent < Struct.new(:entry, :hindrance)
    end

    # The bytes of its photo, or nil, and whether another device has yet to share that. `coming` is what brings another now, as the screen
    # handed it in, or nil, and `trouble` why the last one didn't come, or nil.
    class Photo < Struct.new(:bytes, :to_come, :coming, :trouble)
    end

    # What the kitchen has beside the cake, to print or to send, each a PrintedLine, and all of that as one text.
    class Ticket < Struct.new(:title, :lines, :text)
    end

    # What to ask before an order moves on, or a title of nil once it has: a title, a text, what stands on the button that leaves it as it
    # is, and on the others, by what each answers. After a question of what can hurt somebody, which is `grave`, nobody goes on by a slip.
    class OrderQuestion < Struct.new(:title, :text, :leave, :choices, :grave)
    end

    # What to ask before an order is canceled, and for its fee: what the customer owes, in dollars, a title, a text, and what stands on the
    # button that says so.
    class Cancellation < Struct.new(:question, :fee, :title, :text, :done)
    end

    # A line of a bill, in words. A `sum` stands under the lines that it is of.
    class BillLine < Data.define(:reason, :amount, :sum)
    end

    # What a calendar gets for the pickup of an order, which a screen puts before somebody: the
    # order's id, a title, when it starts and ends, the link by which the app knows it, and all of that as the text of a file that a
    # calendar app opens.
    class CalendarEntry < Data.define(:order, :title, :starts, :ends, :url, :file)
    end

    # What somebody fills in of an order: what a CakeForm has, the id of its `customer`, or nil for a new one, and the rest, with the texts for
    # the `discount` and for the `fee` of a canceled one, in dollars. `photo` is whether it has one.
    class OrderForm < Struct.new(*CakeForm.members, :customer, :name, :phone, :allergy_free, :pickup, :notes, :photo, :rush, :rush_in_words, :paid, :discount, :fee)
    end

    # An order that somebody fills in, or changes to one that is there: what an OrderForm has, whether it is `new`, its title, what it still
    # lacks before somebody can write it down, or nothing, whether they can, whether they would lose something with it, what to ask them then,
    # what stands on the button that leaves it, and what to say of that. `warnings` are what somebody should know before they are done, and
    # `anew` that the cake has to be baked anew, or nil. `waits` stands with a warning that nobody could see before they were done, with a %s
    # for the button to choose again. `written` is the id of the order once it is in the book.
    class Draft < Struct.new(*OrderForm.members, :new, :title, :lacks, :complete, :changed, :question, :discard, :about_losing, :warnings, :anew, :waits, :written)
    end

    # Somebody who ordered before, to choose for another order.
    class Regular < Data.define(:id, :name, :label)
    end

    # All of them, each as a text to choose.
    class Regulars < Struct.new(:names)
    end

    # A Regular for each whose name has what somebody typed.
    class Fitting < Struct.new(:customers)
    end
  end
end
