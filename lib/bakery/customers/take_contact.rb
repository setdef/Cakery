# frozen_string_literal: true

require_relative "../phone"
require_relative "output"

module Bakery
  # Somebody chose a person of their contacts for an order. The order gets their name and number,
  # or goes to the customer whom the bakery knows them as. Where that isn't clear, there is a
  # `question` to answer first, and nothing changes until the last one is answered. It is then one
  # change, to undo as one.
  class TakeContact
    # What to ask next, an Output::ContactQuestion, or nil once nothing is left to do.
    attr_reader :question

    # `known` is a KnowCustomers, `fill` a FillInOrder, `name` what the contacts call them, and `numbers` each of theirs
    # with what it is called there, such as ["mobile", "555-0101"].
    def initialize(known, fill, name, numbers)
      @known = known
      @fill = fill
      @name = name.strip
      which_number(numbers)
    end

    # Takes one of the choices of the question, by its place.
    def answer(index)
      go_on = @go_on
      @question = @go_on = nil
      go_on.call(index)
    end

    private

    def ask(kind, **parts, &go_on)
      @question = Output::ContactQuestion.new(kind:, name: @name, **parts)
      @go_on = go_on
    end

    def order = @fill.order
    def which_number(numbers)
      return who(numbers.first&.last) if numbers.size < 2

      ask(:which_number, choices: numbers) { |index| who(numbers[index].last) }
    end

    def named?(customer) = !@name.empty? && fold(customer.name) == fold(@name)
    def numbered?(customer, phone) = !phone.nil? && Phone.same?(customer.phone, phone)
    def fold(name) = name.split.join(" ").downcase(:fold)

    # Only a customer of the same name and number is taken without a word. Two who have only one
    # of them in common can be two people, and two whom somebody told apart stay apart.
    def who(phone)
      alike = @known.all.map(&:customer).select { |one| named?(one) || numbered?(one, phone) }
      same = alike.select { |one| named?(one) && numbered?(one, phone) }
      return if same.any? { |one| one.id == order.customer.id }
      return replace(same.first, phone) if same.size == 1
      return replace(nil, phone) if alike.empty?

      which(alike, phone)
    end

    def which(alike, phone)
      ask(alike.size == 1 ? :same : :which, choices: alike.map { |one| [one.name, one.phone] }) { |index| replace(alike[index], phone) }
    end

    # What the order is to have in the place of its name and number: those of the customer, where
    # it is one, and else those of the contacts, as far as they have them.
    def offered(known, phone)
      return { name: known.name, phone: known.phone.empty? ? phone : known.phone } if known

      { name: (@name unless @name.empty?), phone: }
    end

    def replace(known, phone)
      parts = offered(known, phone)
      changes = differences(parts)
      return put(known, parts) if changes.empty?

      ask(:replace, changes:) { |index| index.zero? ? put(known, parts) : keep(known, parts) }
    end

    def differences(parts)
      there = order.customer
      name, phone = parts.values_at(:name, :phone)
      changes = [] #: Array[[Symbol, String, String]]
      changes << [:name, there.name, name] unless there.name.empty? || name.nil? || fold(there.name) == fold(name)
      changes << [:phone, there.phone, phone] unless there.phone.empty? || phone.nil? || Phone.same?(there.phone, phone)
      changes
    end

    # Whoever keeps what is there has no more than the empty fields filled. An order that is a
    # customer's already, or would become one's, stays as it is.
    def keep(known, parts)
      there = order.customer
      put(nil, parts.select { |part, _| there.to_h.fetch(part).empty? }) unless known || there.id
    end

    def put(known, parts)
      customer = known ? allergic(known.with(phone: parts.fetch(:phone) || known.phone)) : entered(parts)
      @fill.edit.change(customer:) unless customer == order.customer
    end

    # What somebody typed of the allergies stays with the order, whoever its customer turns out
    # to be, since one that is lost warns nobody.
    def allergic(customer)
      typed.empty? ? customer : customer.with(allergies: customer.allergies | typed)
    end

    # What the order has of them that the book doesn't have of its customer yet.
    def typed
      there = order.customer
      there.allergies - (there.id && @known.find(there.id))&.allergies.to_a
    end

    # Another person in the place of a customer is a new one, and not a new name of theirs.
    def entered(parts)
      there = order.customer.id ? Customer.new(name: "") : order.customer
      allergic(there.with(**parts.compact))
    end
  end
end
