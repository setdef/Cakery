# frozen_string_literal: true

require_relative "../people"
require_relative "output"

module Bakery
  # Several people work in one bakery, each with an account of theirs. Its owner lets the others
  # in, to change it or only to look.
  class WorkTogether
    # Why somebody isn't in the bakery that they opened an invitation to, or can't invite anybody.
    REASONS = %i[later signed_out restricted gone not_invited too_many full old disk yours].freeze

    # `staff` and `settings` are the repositories, `names` is a NamePeople, and `share` a ShareBakery.
    # `membership` says whose bakery it is, or is nil when it belongs to whoever has this device.
    def initialize(staff:, settings:, names:, share:, membership:)
      @staff = staff
      @settings = settings
      @names = names
      @share = share
      @membership = membership
    end

    def may_change? = @staff.may_change?

    # Whether whoever has this device is the one who lets others in.
    def owner? = @membership.nil?
    # Where the bakery of another's is kept, by the name of its zone and the id of its owner, or nil
    # for one that belongs to whoever has this device.
    def place = @membership&.then { |one| [one.zone, one.owner] }
    # Whether the app shares at all. Otherwise nobody can be let in, and nobody hears of it.
    def possible? = !@share.kind.nil?
    # How the sharing stands (ShareBakery::KINDS) while the owner can't let anybody in, or nil.
    def hindrance
      kind = @share.kind
      kind || :nobody unless kind == :shared
    end

    # Who else is in it now, by name.
    def others
      @share.members.except(@staff.people.me.id).map { |id, member| Output::Colleague.new(@staff.people[id].name, id == People::OWNER, member.may_change) }.sort_by { |one| [one.owner ? 0 : 1, one.name.empty? ? 1 : 0, one.name] }
    end
    # The others by the ids that their changes have, each with whether they may change it. It is another
    # one only when somebody comes, goes, or may do something else.
    def company = @share.members.except(@staff.people.me.id).transform_values(&:may_change)
    # Whether nobody else is in it, as far as anybody can tell. A guest never is there alone.
    def alone? = owner? && others.empty?
    # Whether others lose the bakery when its owner ends the sharing.
    def ends_for_others? = owner? && others.any?
    # What the bakery is called, for whoever is invited.
    def bakery = @settings.name

    # What the others call whoever has this device, or nothing before they said it.
    def name = @names.mine
    def call_me(name) = @names.call_me(name)
    # Whether the others can't tell who did what until this person says what they are called.
    def nameless? = (@staff.people.several? || others.any?) && may_change? && name.empty?
  end
end
