# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "cake_view"
require_relative "message_field"

module Bakery
  module IOS
    # A cake whose message somebody types on it. The text view that has the message lies where the
    # icing for it is, in the letters that the cake has. While somebody types, the bottom tier is as
    # large as there is room for, since a cake of many tiers leaves its letters a few points.
    class CakeWriting < C::UIView
      CENTERED = C::NSMutableParagraphStyle.new.tap { |style| style.alignment = C::NSTextAlignmentCenter }

      attr_reader :text

      # The block gets the message after each change of it. `saying` gives the cake with a message that somebody is still
      # typing.
      def self.of(cake, saying:, &) = new.tap { |view| view.set_up(cake, Typist.new(saying, &)) }

      def set_up(cake, typist)
        @typist = typist
        typist.cake = C::WeakRef.new(self)
        self.clips_to_bounds = true
        @picture = CakeView.for(cake)
        @picture.wordless = true
        @text = letters
        [@picture, @text].each { |view| add_subview(view) }
        # Whoever touches the cake anywhere means its message, which has a few points of height.
        add_gesture_recognizer(C::UITapGestureRecognizer.alloc.init_with_target(self, action: :write))
        show(cake)
      end

      # Shows a cake. What somebody is typing on it stays as they type it.
      def show(cake)
        @picture.show(cake)
        @text.text = cake.message unless @text.first_responder?
        fit
      end

      def layout_subviews
        super
        fit
      end

      # Goes in close as somebody begins to type, and back once they are done.
      def move = Kit.motion? ? C::UIView.animate_with_duration(0.3) { fit } : fit

      def write(_tap = nil) = @text.become_first_responder

      # Whether the cake stays close while nobody types, since somebody chooses how the letters look.
      def stay_close=(close)
        @close = close
        move
      end

      # How many points high the line of the message may be, or nil for as high as the cake has it.
      def room=(height)
        return if height == @room

        @room = height
        move
      end

      # Where the line of the message begins, from the top of the view, and how high it is.
      def line_top = @text.frame.origin.y + @text.text_container_inset.top
      def line_height = @text.text_storage.size.height

      # Has a LetterFormat hear what somebody asks for the letters.
      def format=(format)
        @typist.format = format
      end

      # Has a MessageInSight hear when somebody types.
      def sight=(sight)
        @typist.sight = sight
      end

      # Lets go of what the message goes to.
      def let_go = @typist.let_go

      private

      def letters
        view = Letters.new
        view.background_color = C::UIColor.clear_color
        view.scroll_enabled = false
        view.text_container.line_fragment_padding = 0.0
        view.text_container.maximum_number_of_lines = 1
        view.text_alignment = C::NSTextAlignmentCenter
        view.return_key_type = C::UIReturnKeyDone
        view.accessibility_label = Named[:cakes, :message_on_the_cake_itself]
        view.delegate = @typist
        view.register_for_trait_changes([C::UITraitVerticalSizeClass], with_action: "reloadInputViews")
        view
      end

      # Puts the letters where the picture would have them, as large as it would. The system goes on
      # composing some letters for a while, as for Japanese, and another font would end that.
      def fit
        return if bounds.size.height.zero? || @text.marked_text_range

        letters = letters_on_cake
        # The letters are as large as the cake, so a smaller cake brings a line that is too high down.
        letters = letters_on_cake(@room / letters.size.height) if @room && letters.size.height > @room
        # There are none once the cake has let go of what somebody typed.
        return unless letters.length.positive?

        place_text(letters)
        look = letters.attributes_at_index(0, effective_range: nil)
        color_letters(letters)
        @text.typing_attributes = look if @picture.cake.message.empty?
        @text.tint_color = look[C::NSForegroundColorAttributeName]
      end

      # Places the picture, at a part of the size that there is room for, and gives the letters for it.
      def letters_on_cake(part = 1.0)
        place_picture(part)
        words = @text.text.to_s
        cake = @typist.saying(words.empty? ? Named[:cakes, :message] : words) || @picture.cake
        size = @picture.bounds.size
        LETTERS.fitting(cake, DrawnCake.of(cake).fitting(size.width, size.height))
      end

      # The line is in the middle of the message's place on the picture. Some fonts make it higher than
      # that place, and the text view would cut off what it has no height for.
      def place_text(letters)
        size = @picture.bounds.size
        space = DrawnCake.of(@picture.cake).fitting(size.width, size.height).message
        place = @picture.convert_rect(C::CGRect[space.left, space.top, space.width, space.height], to_view: self)
        line = letters.size.height
        more = [line - place.size.height, 0.0].max
        @text.frame = C::CGRect[place.origin.x, place.origin.y - (more / 2), place.size.width, place.size.height + more]
        @text.text_container_inset = C::UIEdgeInsets[[(place.size.height - line) / 2, 0.0].max, 0.0, 0.0, 0.0]
      end

      # Gives what is typed the looks of the same letters, and leaves the cursor where it is.
      def color_letters(letters)
        storage = @text.text_storage
        return unless storage.length == letters.length && storage.length.positive?

        storage.begin_editing
        letters.enumerate_attributes_in_range(C::NSRange[0, letters.length], options: 0) { |look, range, _stop| storage.set_attributes({ **look.to_h, C::NSParagraphStyleAttributeName => CENTERED }, range:) }
        storage.end_editing
      end

      # The cake stands on the bottom of the view, in the middle.
      def place_picture(part)
        cake = DrawnCake.of(@picture.cake)
        wide, high = [cake.width, cake.height]
        room = bounds.size
        across = room.width / wide
        points = part * [across, room.height / (@close || @text.first_responder? ? cake.close_up : high)].min
        @picture.frame = C::CGRect[(room.width - (wide * points)) / 2, room.height - (high * points), wide * points, high * points]
      end

      # Where the message is typed, with the greetings above the keyboard, and what leads to the format.
      class Letters < C::UITextView
        # Held sideways, an iPhone has room between the title and the keyboard for the message alone.
        def input_accessory_view_controller = low? ? nil : @greetings ||= Greetings.for(self)
        def low? = trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact

        # What a keyboard on a cable or by Bluetooth can ask for, by its key. iPadOS shows the names.
        COMMANDS = { "b" => %i[bold make_bold], "i" => %i[italic make_italic], "u" => %i[underline make_underlined], "t" => %i[format show_format] }.freeze

        def key_commands
          COMMANDS.map { |key, (name, action)| C::UIKeyCommand.command_with_title(Named[:cakes, name], image: nil, action:, input: key, modifier_flags: C::UIKeyModifierCommand, property_list: nil) }
        end

        def make_bold(_sender) = delegate.style("bold")
        def make_italic(_sender) = delegate.style("italic")
        def make_underlined(_sender) = delegate.style("underline")
        def show_format(_sender) = format

        # VoiceOver offers this for the message by a swipe up or down.
        def accessibility_custom_actions = [C::UIAccessibilityCustomAction.alloc.init_with_name(Named[:cakes, :format], target: self, selector: :format_aloud)]
        def format_aloud = true.tap { format }
        def format = delegate.format
      end

      # Hears what somebody types, and keeps it to one line.
      class Typist < C::NSObject
        adopt :UITextViewDelegate

        # The CakeWriting that somebody types on, which has this.
        attr_accessor :cake
        # The LetterFormat for the letters.
        attr_writer :format
        # The MessageInSight for the sheet that the cake is in.
        attr_writer :sight

        def initialize(saying, &typed)
          super()
          @saying = saying
          @typed = typed
        end

        def let_go = @typed = @saying = @format = @sight = nil
        def saying(words) = @saying&.call(words)
        def format = @format&.open
        def style(name) = @format&.switch(name)
        def text_view_did_change(view) = @typed&.call(view.text)
        def text_view_should_begin_editing(_view) = true.tap { @sight&.begin }
        def text_view_did_begin_editing(_view) = cake.move
        def text_view_did_end_editing(_view) = cake.move.then { @sight&.look }

        # The return key puts the keyboard away. A text of several lines that somebody pastes goes on
        # in one. The menu of what somebody selected leads to the format too.
        def text_view(view, should_change_text_in_range: nil, replacement_text: nil, edit_menu_for_text_in_ranges: nil, suggested_actions: nil)
          return edit_menu(suggested_actions) if edit_menu_for_text_in_ranges
          return true unless replacement_text.include?("\n")

          if replacement_text == "\n"
            view.resign_first_responder
          else
            view.selected_range = should_change_text_in_range
            view.insert_text(replacement_text.split("\n").join(" "))
          end
          false
        end

        private

        # Held sideways, this is the one way to the format for a finger, so it goes on the menu's
        # first page. Upright, the bar has a button, and Cut and Copy stay where people reach for them.
        def edit_menu(suggested)
          format = Kit.action(Named[:cakes, :format_letters], "textformat", &Greetings.formatting(cake.text))
          Kit.menu("", cake.text.low? ? [format, *suggested.to_a] : [*suggested.to_a, format])
        end
      end
    end
  end
end
