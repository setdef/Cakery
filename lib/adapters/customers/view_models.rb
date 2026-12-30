# frozen_string_literal: true

module Bakery
  module ViewModels
    # A customer in the table of a Mac, with a text for each column.
    class CustomerRow < Data.define(:id, :name, :phone, :allergies, :orders, :latest)
    end

    # A customer in the list of an iPhone or iPad, with all that stands under the name.
    class CustomerCell < Data.define(:id, :name, :summary)
    end

    # A form to put right what is known of a customer: its title, what is in it, whether it can be written down, whether somebody
    # would lose something with it, what to ask them then, and what stands on the button that leaves it.
    class CustomerForm < Struct.new(:title, :name, :phone, :complete, :changed, :question, :discard)
    end

    # What there is to say before the bakery forgets a customer, by their id, or nil once they are gone: whether that is `possible`, a Notice that
    # it `waits` for a cake of theirs to come, or nil, what to ask before it, a Notice, and what stands on the button for it.
    class Forgetting < Struct.new(:customer, :possible, :waits, :question, :act)
    end

    # What to ask about a person of the contacts, with what somebody can choose, or a title of nil once nothing is left to do.
    class ContactQuestion < Struct.new(:title, :text, :choices)
    end

    # Who has ordered here: a row for each customer whom somebody looks for, the About of the selected one, or nil, and what to say in the
    # place of none, or nil.
    class CustomersList < Struct.new(:rows, :card, :nothing)
    end

    # One customer, by their name, or nil once they are gone, what is known of them, by its captions, and an OrderRow for each order.
    class CustomerPage < Struct.new(:name, :facts, :orders)
    end
  end
end
