# frozen_string_literal: true

require_relative "open_bakery"
require_relative "output"
require_relative "../common/telling_reasons"

module Bakery
  # Somebody opens the bakery, and hears what stands in the way, or what became of it.
  class SeeOpening
    # `bakery` is an OpenBakery, and `output` answers _OpeningOutput. With `reachable`, the bakery's owner can get at where it is kept,
    # as in a Mac's Finder, and hears of the place.
    def initialize(bakery, output, reachable: false)
      @bakery = bakery
      @output = output
      @reachable = reachable
    end

    def look
      @output.opening(Output::Opening.new(takes_long: @bakery.takes_long?, open: @bakery.open?, places: @bakery.places, place:, copyable: @bakery.copyable?, lockable: @bakery.lockable?, opens_locked: @bakery.opens_locked?))
    end

    # Each of these does something, and tells `output` why the bakery isn't open then, or nil.
    def open = tell(@bakery.open)
    # Does what somebody chose there, and opens it again. The screen brings back a copy itself, since it has to ask which.
    def answer(choice)
      case choice
      when :go_on then tell(@bakery.go_on_without_damage)
      when :begin_anew then tell(@bakery.begin_anew)
      else open
      end
    end

    def begin_with(choice) = tell(choice == :look_around ? @bakery.look_around : @bakery.begin_empty)
    # Something else went wrong as the app opened.
    def fault(error) = tell(@bakery.fault(error))
    # What to ask somebody who has no bakery yet, with what SeeSharing#start had told them.
    def welcome(text) = @output.welcome(text)
    # Does a little of what lets the bakery open quickly the next time, and tells `output` whether there is more to do.
    def prepare = @output.prepared(@bakery.prepare)

    # What somebody has yet to hear of a bakery of another's, or nil. They hear it once.
    def hear
      word = @bakery.word
      @output.word(word && Output::Word.new(name: word.name, out: word.out, lost: word.lost.map { |one| [one.act, Time.at(one.at / 1000)] }))
    end

    # Lets somebody into the bakery of an invitation that they opened, and out of the one of another's that is open. The block hears once
    # that `output` was told why that wasn't possible, or nil.
    def accept(invitation)
      @bakery.accept(invitation) do |why|
        @output.came_in(why)
        yield
      end
    end

    def leave
      @bakery.leave do |left|
        @output.left(left)
        yield
      end
    end

    # What to ask somebody before they leave it, by its name, or nil in a bakery that belongs to them.
    def about_to_leave = @output.about_to_leave(@bakery.membership&.called)

    # What copies of a day are called, what to ask for the one at a path, by its name, or nil where no password locks it, and what to ask
    # before one takes the place of what there is.
    def name_copies(date) = @output.copy_names(date)
    def ask_password(path, name) = @output.password_wanted((name if @bakery.locked?(path)))
    def about_to_bring_back(name) = @output.about_to_bring_back(name, aside, @bakery.share&.comes_back? || false)

    # The block hears each time that `output` was told of a change that couldn't be kept.
    def when_not_kept
      @bakery.records.when_not_kept do |error|
        @output.not_kept(TellingReasons.of(error))
        yield
      end
    end

    private

    # Where it is kept, for an owner who can get there, or nil. Whoever is in the bakery of another's
    # could copy it from there.
    def place = (@bakery.keeper.path if @reachable && @bakery.copyable?)

    def aside = (@bakery.keeper.aside if @reachable)

    def tell(trouble)
      @output.unopened(trouble && Output::Unopened.new(kind: trouble.kind, reason: trouble.reason, place: (place if trouble.kind == :fault), aside:))
    end
  end
end
