# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Who is in the bakery, in the settings: for an owner, with the way to invite others, and for
    # whoever is in the bakery of another's, with the way out.
    class PeoplePane < Step::NSObject
      WIDTH = 400

      attr_reader :view, :name, :invite

      # `people` and `share` each are a controller and its view model, of who is in the bakery and of how it is shared, and `office` answers
      # `invite_people` and `leave_bakery`. `help` is the HelpWindow, or nil. The block is called after
      # each change of what shows.
      def initialize(people, share, office, help = nil, &changed)
        super()
        @controller, @people = people
        @controller.look
        @changed = changed
        @everyone = Build.column(spacing: 8)
        @invite = Build.button("", office, :invite_people)
        @hindrance = note
        @ending = note
        @name = TextField.with(@people.name, width: 200, example: Named[:staff, :such_as_wren])
        name.target = self
        name.action = :call_me
        name.cell&.sends_action_on_end_editing = true
        @view = Build.column(@everyone, *(@people.owner ? owner_s : guest_s(office)), name_row, *[help&.button(:people)].compact, spacing: 14)
        share.first.watch { show }
        show
      end

      # What the others call whoever has this Mac from now on.
      def call_me(_sender)
        @controller.name(name.text)
        @controller.look
        name.text = @people.name
      end

      # Shows who is in it now, and what somebody can do about it.
      def show
        @controller.look
        @everyone.arranged_subviews.to_a.each(&:remove_from_superview)
        @people.everyone.each { |one| @everyone.add_arranged_subview(Build.row(Build.width(Build.label(one.name), 200), Build.note(one.role))) }
        invite.title = "#{@people.invite}…"
        invite.enabled = @people.hindrance.nil?
        say(@hindrance, @people.hindrance)
        say(@ending, @people.about_ending)
        @name_row&.hidden = !@people.nameable
        name.text = @people.name unless name.current_editor
        @changed.call
      end

      private

      def note = Build.explanation("", WIDTH).tap { |text| text.text_color = Step::NSColor.secondary_label_color }

      def say(note, text)
        note.string_value = text.to_s
        note.hidden = text.nil?
      end

      def owner_s = [Build.explanation(@people.about_inviting, WIDTH), invite, @hindrance, @ending]
      def guest_s(office) = [Build.button(Named[:staff, :leave_bakery], office, :leave_bakery)]

      def name_row = @name_row = Build.column(Build.form({ Named[:staff, :your_name] => name }), note.tap { |text| text.string_value = @people.about_name }, spacing: 6)
    end
  end
end
