# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What a cake is like, in controls.
    class CakeFields < Step::NSObject
      attr_reader :view, :sheet

      # `subject` has the `form` to show, and `filling` to change it. The block hears of each change.
      def initialize(subject, &changed)
        super()
        @subject = subject
        @changed = changed
        @view = grid
      end

      def show(form)
        @fields.each { |field| field.show(form) }
        [@flavors, @more_fonts].each { |control| control.enabled = form&.editable || false }
        @flavors.show if form
      end

      def filling = @subject.filling

      # The font panel's action, which it sends to the first responder, or to the target
      # that the font manager has. While somebody writes the message, it is about the letters there.
      def change_font(manager)
        editor = @message.current_editor
        return editor.change_font(manager) if editor.is_a?(MessageEditor)

        @subject.form&.then { |form| @subject.filling&.first&.font(manager.convert_font(font(form.font)).family_name.to_s) if form.editable }
      end

      def show_fonts(_sender)
        manager = Step::NSFontManager.shared_font_manager
        manager.target = self
        @subject.form&.then { |form| manager.set_selected_font(font(form.font), is_multiple: false) }
        manager.order_front_font_panel(self)
      end

      private

      def font(name) = Step::NSFont.font_with_name(name, size: 18) || Step::NSFont.system_font_of_size(18)

      def grid
        @piping = Build.note("")
        @fields = [tiers, stepper, sizes, shape, icing, message, fonts, piping]
        @flavors = flavors
        tiers, stepper, sizes, shape, icing, message, fonts, piping = @fields.map(&:control)
        @more_fonts = Build.button(Named[:cakes, :fonts], self, :show_fonts)
        Build.form({ Named[:cakes, :tiers] => Build.row(tiers, stepper), Named[:cakes, :sizes] => Build.row(sizes, Build.note(Named[:cakes, :inches])), Named[:cakes, :shape] => shape, Named[:cakes, :flavors] => @flavors.view, Named[:cakes, :icing] => Build.row(Build.label(" "), icing, spacing: 0),
                   Named[:cakes, :message] => message, Named[:cakes, :font] => Build.row(fonts, @more_fonts), Named[:cakes, :piping] => Build.row(piping, @piping) }, tops: { Named[:cakes, :flavors] => 3 })
      end

      def field(control, change:, show:) = Field.new(@subject, control, show:, change: lambda { |used, controller|
        change.call(used, controller)
        @changed&.call
      })

      # The number of tiers, to type or to step through.
      def tiers
        number = Step::NSTextField.text_field_with_string("1")
        number.formatter = Step::NSNumberFormatter.new
        Build.width(number, 36)
        field(number, show: ->(control, form) { control.integer_value = form.tiers }, change: ->(control, controller) { controller.tiers(control.integer_value) })
      end

      def stepper
        stepper = Step::NSStepper.new
        stepper.min_value = 1
        stepper.value_wraps = false
        field(stepper, show: lambda { |control, form|
          control.max_value = form.most_tiers
          control.integer_value = form.tiers
        }, change: ->(control, controller) { controller.step_tiers(control.integer_value) })
      end

      # The size of each tier, from the top, in one text.
      def sizes
        text = SizesField.with(width: 120, example: Named[:cakes, :such_as_sizes], says: Named[:cakes, :sizes_in_inches_from_the_top])
        text.tool_tip = Named[:cakes, :from_the_top_such_as_6]
        text.reads = ->(typed) { sizes?(typed) }
        field(text, show: ->(control, form) { (control.text = form.sizes) && control.show_whether_wrong }, change: ->(control, controller) { sizes?(control.text) ? controller.sizes(control.text) : Step.ns_beep })
      end

      # Whether a text says the sizes of the tiers, or nil with no cake.
      def sizes?(text)
        controller, form = @subject.filling
        controller&.check_sizes(text)
        form&.sizes_fit
      end

      def shape
        field(Choice.of([], width: 120, says: Named[:cakes, :shape]), show: lambda { |control, form|
          control.list(form.shapes)
          control.string_value = form.shape
        }, change: ->(control, controller) { controller.shape(control.text) })
      end

      def flavors
        more = { more: Named[:cakes, :new_flavor], unknown: method(:add_flavor) } if @subject.respond_to?(:house)
        Picks.new(Named[:cakes, :flavors], -> { @subject.filling&.last&.fetch(:flavors) }, **more.to_h, &@changed)
      end

      # Asks for a flavor that the bakery hasn't baked before, which the cake then has too.
      def add_flavor(name)
        window = view.window or return
        @sheet = FlavorSheet.new(@subject.house.recipe(name:)) { |id| @subject.filling&.first&.add_flavor(id) }
        @sheet.open_on(window)
      end

      # A click opens the color panel.
      def icing
        well = Step::NSColorWell.new
        well.color_well_style = Step::NSColorWellStyleExpanded
        field(well, show: ->(control, form) { control.color = Build.color(form.icing) }, change: ->(control, controller) { controller.icing(Build.amounts(control.color)) })
      end

      def message
        @message = MessageField.for(self)
        field(@message, show: ->(control, form) { control.show(form.look) }, change: ->(control, controller) { controller.message(control.string_value) })
      end

      # The bakery's fonts, and whichever other the font panel gave the cake.
      def fonts
        menu = Step::NSPopUpButton.alloc.init_with_frame(Step::CGRect[0, 0, 0, 0], pulls_down: false)
        field(menu, show: lambda { |control, form|
          control.remove_all_items
          control.add_items_with_titles(form.fonts)
          control.select_item_with_title(form.font)
        }, change: ->(control, controller) { controller.font(control.title_of_selected_item.to_s) })
      end

      def piping
        slider = Step::NSSlider.slider_with_value(1, min_value: 0, max_value: 1, target: nil, action: nil)
        slider.allows_tick_mark_values_only = true
        Build.width(slider, 140)
        field(slider, show: lambda { |control, form|
          control.max_value = form.most_piping
          control.number_of_tick_marks = form.most_piping + 1
          control.integer_value = form.piping
          @piping.string_value = form.piping_in_words
        }, change: ->(control, controller) { controller.piping(control.integer_value) })
      end
    end
  end
end
