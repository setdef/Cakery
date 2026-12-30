# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the panel for a copy's place has below the name: whether a password locks the copy.
    class LockChoice < Step::NSObject
      attr_reader :box

      # `plain` and `locked` are what a copy of each kind is called, of which only the ends differ.
      def initialize(panel, plain, locked)
        super()
        @panel = panel
        @ending = File.extname(locked)
        @box = Step::NSButton.checkbox_with_title(Named[:opening, :lock_it_with_a_password], target: self, action: :choose)
        panel.name_field_string_value = plain
        panel.accessory_view = Build.fill(Step::NSView.new, box, margin: 12)
        show
      end

      def locked? = box.state == Step::NSControlStateValueOn

      # Keeps the name that somebody typed, and gives it the end that the kind of copy has.
      def choose(_sender)
        name = @panel.name_field_string_value.to_s.delete_suffix(@ending)
        @panel.name_field_string_value = locked? ? "#{name}#{@ending}" : name
        show
      end

      private

      def show = @panel.message = locked? ? Named[:opening, :the_copy_is_a_file] : Named[:opening, :the_copy_is_a_folder]
    end

    # Asks for a password in an alert. A field has it only until somebody has answered.
    class PasswordQuestion < Step::NSObject
      adopt :NSTextFieldDelegate

      WIDTH = 320

      attr_reader :alert, :note

      # `notice` is what to say, `fields` has the content type of each field by its caption, and `done`
      # is what the button is called. The block gets what is in the fields after each key, and gives
      # whether that will do, and what to say of it, or nil. `help` is the HelpWindow, or nil.
      def initialize(notice, fields, done, help: nil, &judge)
        super()
        @judge = judge
        rows = fields.to_h { |caption, kind| [caption, field(caption, kind)] }
        @fields = rows.values
        @note = Build.explanation("", WIDTH)
        @alert = MacOS.alert(notice.title, notice.text, [done, Named[:common, :cancel]])
        help&.offer(alert, notice.help)
        content = Build.column(*rows.flat_map { |caption, one| [Build.label("#{caption}:"), one] }, @note, spacing: 6)
        # An alert goes by the frame of what is in it. The note has room for its two lines from the start.
        Build.height(@note, 34)
        content.frame_size = content.fitting_size
        alert.accessory_view = content
        alert.window.initial_first_responder = @fields.first
        look
      end

      # Gives what somebody typed in each field, or nil once they would rather not.
      def ask
        typed if alert.run_modal == Step::NSAlertFirstButtonReturn
      ensure
        @fields.each { |one| one.string_value = "" }
      end

      def control_text_did_change(_notification) = look

      private

      def typed = @fields.map { |one| one.string_value.to_s }

      def look
        enough, words = @judge.call(*typed)
        alert.buttons.first_object.enabled = enough
        return if note.string_value.to_s == words.to_s

        note.string_value = words.to_s
        MacOS.announce(words) if words
      end

      # The content type is what a password manager goes by.
      def field(caption, kind)
        Build.width(Step::NSSecureTextField.new, WIDTH).tap do |field|
          field.content_type = kind
          field.accessibility_label = caption
          field.delegate = self
        end
      end
    end

    # A small window with how far a copy is, as the Finder has one for copying. The copy goes on in it,
    # a little in each turn of the app, so whoever is at work goes on too.
    class CopyWindow < Step::NSObject
      WIDTH = 320
      # In seconds, between two turns.
      BETWEEN = 0.01

      attr_reader :window, :bar

      # `copy` is the controller and the view model of one that is on its way. The block is called once there is no more to do, unless
      # somebody stopped it.
      def initialize(copy, &ended)
        super()
        @controller, @copy = copy
        @controller.look
        @ended = ended
        @words = Build.note("")
        @bar = Step::NSProgressIndicator.new
        bar.max_value = 1.0
        bar.accessibility_label = @copy.title
        stop = Build.button(Named[:common, :stop], self, :stop)
        stop.key_equivalent = "\e"
        content = Build.column(Build.title(@copy.title), Build.width(bar, WIDTH), Build.width(Build.row(@words, Build.space, stop), WIDTH), spacing: 10)
        @window = Build.news(Office::NAME, Build.fill(Step::NSView.new, content, margin: 20))
        show
      end

      # Somebody can go on in the other windows meanwhile.
      def open
        @controller.begin
        return end_at_once unless @copy.more

        show
        window.make_key_and_order_front(nil)
        begin_turns
        self
      end

      # Nobody can, until it has ended. Returns whether it came to its end.
      def wait
        @controller.begin
        return true unless @copy.more

        show
        begin_turns
        Step::NSApplication.shared_application.run_modal_for_window(window) if @turns
        # An invitation ends the wait too. The copy would go on by itself, and take the bakery’s place.
        stop(nil) if under_way?
        window.order_out(nil)
        !@stopped
      end

      def under_way? = !@turns.nil?

      def stop(_sender)
        @stopped = true
        leave
        @controller.stop
      end

      private

      def end_at_once
        @ended&.call
        self
      end

      # In the common modes, so that it goes on while a menu is open.
      def begin_turns
        @turns = turns = Step::NSTimer.timer_with_time_interval(BETWEEN, repeats: true) { |_timer| go_on }
        Step::NSRunLoop.main_run_loop.add_timer(turns, for_mode: Step::NSRunLoopCommonModes)
      end

      def go_on
        @controller.go_on
        return show if @copy.more

        leave
        @ended&.call
      end

      def show
        bar.indeterminate = @copy.done.zero?
        bar.double_value = @copy.done
        bar.indeterminate? ? bar.start_animation(nil) : bar.stop_animation(nil)
        @words.string_value = @copy.words
      end

      def leave
        @turns&.invalidate
        @turns = nil
        window.order_out(nil)
        MacOS.stop_waiting if Step::NSApplication.shared_application.modal_window == window
      end
    end
  end
end
