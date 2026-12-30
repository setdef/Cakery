# frozen_string_literal: true

module Bakery
  # Writes into the book what the people are called who work at the bakery, once somebody's
  # device knows it. So everybody can see who did what, also after one of them has left.
  # Nothing undoes this, since nobody did it.
  #
  # What somebody said themselves counts. iCloud knows the names of few, such as of those whom the
  # owner has among their contacts.
  class NamePeople
    # `staff` is the repository of these, and `acts` has each act count as one, that nothing undoes.
    def initialize(staff:, acts:)
      @staff = staff
      @acts = acts
    end

    # Takes what iCloud calls people, by their ids, for those whom nobody has named yet. An empty
    # name says nothing.
    def call(names)
      return unless @staff.may_change?

      others = names.reject { |id, name| name.empty? || !@staff.people[id].name.empty? }
      write(others) if others.any?
    end

    # What the others call whoever is at this device, and what that person says it is from now on.
    def mine = @staff.people.me.name
    def call_me(name)
      name = name.strip
      write(@staff.people.me.id => name) unless name.empty? || name == mine
    end

    private

    def write(names) = @acts.act("Name People") { names.each { |id, name| @staff.rename(id, name) } }
  end
end
