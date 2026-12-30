# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Whether the app says why it would see somebody's contacts, as one that is packaged can.
    # macOS ends an app that sees them without that, and nothing says whether the system's
    # picker does.
    def self.contacts_explained? = !Step::NSBundle.main_bundle.object_for_info_dictionary_key("NSContactsUsageDescription").nil?

    # A field for a date, whose stepper has the name of the field for VoiceOver. AppKit makes that as
    # somebody asks for it, with no name.
    class DateField < Step::NSDatePicker
      def accessibility_children
        super.tap { |parts| parts.to_a.flat_map { |part| Build.within(part, Step::NSAccessibilityIncrementorRole) }.each { |stepper| stepper.accessibility_label = accessibility_label } }
      end
    end

    # Who wants the cake and when, in controls.
    class CustomerFields < Step::NSObject
      adopt :NSTextViewDelegate

      attr_reader :view, :photo

      def initialize(subject)
        super()
        @subject = subject
        @typing = Step::NSUndoManager.new
        @photo = PhotoFields.new(subject)
        @fields = [name, phone, pickup, no_allergies]
        @allergies = Picks.new(Named[:customers, :allergies], -> { subject.filling&.last&.fetch(:allergies) }, example: Named[:customers, :such_as_milk])
        @contacts = (ContactFields.new(subject) if MacOS.contacts_explained?)
        @view = Build.form(rows, tops: { Named[:customers, :allergies] => 3, Named[:customers, :photo] => 3, Named[:customers, :notes] => 0 })
      end

      def show(form)
        @fields.each { |field| field.show(form) }
        editable = form&.editable || false
        @allergies.enabled = editable
        @notes.editable = editable
        @photo.show(form)
        @contacts&.show(form)
        return unless form

        @allergies.show
        @notes.string = form.notes if @notes.string != form.notes && @notes.window&.first_responder != @notes
      end

      def text_did_end_editing(_notification)
        @typing.remove_all_actions
        @subject.filling&.first&.notes(@notes.string.to_s) if @notes.editable?
      end

      # Typing in the notes is undone while somebody types. What they wrote is one act after that.
      def undo_manager_for_text_view(_view) = @typing

      def first_control = @fields.first.control

      private

      def rows
        name, phone, pickup, none = @fields.map(&:control)
        button = @contacts&.view
        contacts = {} #: Hash[String, Step::NSView]
        contacts[Named[:customers, :contacts]] = button if button
        { Named[:customers, :name] => name, Named[:customers, :phone] => phone, **contacts, Named[:customers, :pickup] => pickup, Named[:customers, :allergies] => Build.column(@allergies.view, none, spacing: 6), Named[:customers, :photo] => @photo.view, Named[:customers, :notes] => notes }
      end

      # Nobody may take an empty field for that.
      def no_allergies
        field(Step::NSButton.checkbox_with_title(Named[:customers, :asked_and_has_none], target: nil, action: nil),
              show: ->(control, form) { control.state = form.allergy_free ? Step::NSControlStateValueOn : Step::NSControlStateValueOff },
              change: ->(control, controller) { controller.allergy_free(control.state == Step::NSControlStateValueOn) })
      end

      def field(control, change:, show:) = Field.new(@subject, control, show:, change:)

      # Whoever ordered before is on the list, with their phone, which tells two of one name
      # apart. Somebody else of that name is typed without it.
      def name
        box = Step::NSComboBox.new
        subject = @subject
        Regulars.new { Looked.at(subject.filling&.last&.fetch(:regulars))&.names.to_a }.offer_in(box)
        Build.width(box, 190)
        field(box, show: ->(control, form) { control.string_value = form.name }, change: ->(control, controller) { controller.enter_name(control.string_value) })
      end

      def phone
        text = Step::NSTextField.text_field_with_string("")
        Build.width(text, 120)
        field(text, show: ->(control, form) { control.string_value = form.phone }, change: ->(control, controller) { controller.phone(control.string_value) })
      end

      def pickup
        picker = DateField.new
        picker.date_picker_style = Step::NSDatePickerStyleTextFieldAndStepper
        picker.date_picker_elements = Step::NSDatePickerElementFlagYearMonthDay | Step::NSDatePickerElementFlagHourMinute
        picker.presents_calendar_overlay = true
        field(picker, show: ->(control, form) { control.date_value = Step::NSDate.date_with_time_interval_since1970(form.pickup.to_f) },
                      change: ->(control, controller) { controller.pickup(Time.at(control.date_value.time_interval_since1970)) })
      end

      def notes
        @notes = TextArea.sized(200, 90, says: Named[:customers, :notes])
        @notes.delegate = self
        @notes.uses_find_bar = true
        @notes.framed
      end
    end
  end
end
