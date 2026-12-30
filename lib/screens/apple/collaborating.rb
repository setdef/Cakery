# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"

Step.framework("SharedWithYou")

module Bakery
  # What a Mac, an iPhone, and an iPad do alike to show the system's Collaboration button in a bar
  # for as long as somebody else is in the bakery. A click or a tap shows who that is.
  #
  # The system's popover has ways to write to the others and to call them, which are for nobody while
  # iCloud hasn't given the share. Until then, the app shows the people in a popover of its own.
  #
  # Whoever includes this is the delegate of the SWCollaborationView, whose messages it passes on to
  # `opens?` and `closed`. It has `@people`, the controller and the view model of who is in the bakery, and `@invitations`, an
  # Invitations, and answers these:
  #
  # - `wear(item, view)` puts the view into the item of the bar.
  # - `name(view)` has VoiceOver call it by the `spoken` of these.
  # - `list` makes a stack view with nothing but the button that leads to the settings.
  # - `scrolling(list)` puts that into what scrolls where the popover has no room for all of it.
  # - `row` makes one for somebody, and `write(row, colleague)` says who it is.
  # - `open_without_share(view, list)` shows a list at the view, and calls `closed` in the end.
  module Collaborating
    def title = people.title

    private

    # Who is in the bakery now, a ViewModels::People.
    def people
      controller, shown = @people
      controller.look
      shown
    end

    # Notes the item of the bar, which is another one each time that somebody puts the button back.
    # Ruby can't see what the item has in it: the view, whose delegate this is, and the button there,
    # whose target it is. With another reference to any of them, none would ever go.
    def begin_in(item)
      item.hidden = true
      @item = Step::WeakRef.new(item)
      @shown = nil
      show
      item
    end

    # The item, or nil once the bar doesn't have it any more.
    def place = (@item if @item&.weakref_alive?)

    # Whether the button is to be seen. Where a bar isn't always the one for it, more has to be so.
    def wanted? = people.together

    # The system takes a share only as it makes the view, so there is another view whenever somebody
    # comes or goes, or may do something else. A popover goes with its view, so while somebody has it
    # open, only what it says changes. The button doesn't wait for the share.
    def show
      item = place or return
      return take_in if @open

      item.hidden = !wanted?
      return if item.hidden?

      company = people.company
      put(Step::NSItemProvider.new, company) unless company == @shown
      ask_for_share unless @whole || @asking
    end

    def ask_for_share
      asked = @shown || {} #: Hash[String, bool]
      @asking = true
      @invitations.provide(people.place) do |provider|
        @asking = false
        next show unless asked == @shown && !@open

        put(provider, asked) if provider.registered_type_identifiers.count.positive?
      end
    end

    def put(provider, company)
      @shown = company
      @whole = provider.registered_type_identifiers.count.positive?
      item = place or return
      wear(item, view(provider))
    end

    def view(provider)
      view = Step::SWCollaborationView.alloc.init_with_item_provider(provider)
      view.header_title = people.bakery
      view.delegate = self
      # That would show the system's screen before the owner has read what whoever they invite sees.
      view.show_manage_button = false
      @view = Step::WeakRef.new(view)
      view.content_view = scrolling(begun_list) if @whole
      count(view)
      view
    end

    # Whether the system shows its popover, which somebody asked for.
    def opens?(view)
      @open = true
      @whole ? fill : open_without_share(view, begun_list)
      @whole
    end

    # What came meanwhile shows a turn later, since the system isn't done with the view yet.
    def closed
      @open = false
      Step.on_main_async { show }
    end

    # Says in the open popover, and on the button, what is so now.
    def take_in
      count(@view) if @view&.weakref_alive?
      fill
    end

    def count(view)
      view.active_participant_count = people.everyone.size
      name(view)
    end

    def begun_list
      made = list
      @list = Step::WeakRef.new(made)
      fill
      made
    end

    # Writes into the rows that are there, so that VoiceOver and the keyboard stay where they are.
    def fill
      return unless @list&.weakref_alive?

      rows = @list.arranged_subviews.to_a[0...-1].to_a
      everyone = people.everyone
      everyone.each_with_index { |one, at| write(rows[at] || row.tap { |made| @list.insert_arranged_subview(made, at_index: at) }, one) }
      rows.drop(everyone.size).each(&:remove_from_superview)
    end
  end
end
