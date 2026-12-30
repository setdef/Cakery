# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Short names for what every screen is made of.
    module Build
      module_function

      # Whether the app may move something on the screen. It is asked each time, since somebody can turn
      # on Reduce Motion while the app runs.
      def motion? = !Step::NSWorkspace.shared_workspace.accessibility_display_should_reduce_motion

      # A text that ends in dots where there is no room for it.
      def label(text)
        Step::NSTextField.label_with_string(text).tap do |label|
          label.line_break_mode = Step::NSLineBreakByTruncatingTail
          label.set_content_compression_resistance_priority(200.0, for_orientation: Step::NSLayoutConstraintOrientationHorizontal)
        end
      end

      # A text of several lines.
      def explanation(text, width) = Step::NSTextField.wrapping_label_with_string(text).tap { |label| label.preferred_max_layout_width = width }
      # A hint beside a control.
      def note(text) = label(text).tap { |label| label.text_color = Step::NSColor.secondary_label_color }

      def warning_sign(meaning)
        Step::NSImageView.image_view_with_image(symbol("exclamationmark.triangle.fill", meaning)).tap { |sign| sign.content_tint_color = Step::NSColor.system_orange_color }
      end

      # Rows of a form, each with its caption, which VoiceOver says of a control too. What is
      # taller than a line has its caption at the top, so many points down as `tops` has.
      def form(rows, tops: {})
        rows.each { |caption, control| (control.is_a?(Step::NSStackView) ? control.arranged_subviews.to_a : [control]).each { |one| say(one, caption) } }
        captions = rows.map { |caption, control| [Step::NSTextField.label_with_string("#{caption}:"), control] }
        Step::NSGridView.grid_view_with_views(captions).tap do |grid|
          grid.row_spacing = 12
          grid.row_alignment = Numbers::NSGridRowAlignmentFirstBaseline
          grid.column_at_index(0).x_placement = Numbers::NSGridCellPlacementTrailing
          rows.keys.each_with_index { |caption, row| lower(grid.row_at_index(row), tops[caption]) if tops.key?(caption) }
        end
      end

      # Puts a row's caption beside the first line of what it is for.
      def lower(row, points)
        row.row_alignment = Numbers::NSGridRowAlignmentNone
        cell = row.cell_at_index(0)
        cell.y_placement = Numbers::NSGridCellPlacementNone
        cell.custom_placement_constraints = [cell.content_view.top_anchor.constraint_equal_to_anchor(row.cell_at_index(1).content_view.top_anchor, constant: points)]
      end

      # Has VoiceOver call a control by its caption, unless it has a name or a title.
      def say(control, caption)
        return unless control.is_a?(Step::NSControl) && control.accessibility_label.to_s.empty?
        return if control.is_a?(Step::NSTextField) && !control.editable?
        return if control.is_a?(Step::NSButton) && !control.is_a?(Step::NSPopUpButton) && !control.title.to_s.empty?

        control.accessibility_label = caption
      end

      # What VoiceOver finds of a role in a view, however deep. Some of it is no view, as the stepper
      # in the field for a date.
      def within(element, role)
        return [element] if element.accessibility_role == role

        element.accessibility_children.to_a.select { |one| one.responds_to_selector("accessibilityRole") }.flat_map { |one| within(one, role) }
      end

      def title(text) = label(text).tap { |label| label.font = Step::NSFont.bold_system_font_of_size(17) }

      def row(*views, spacing: 8) = stack(views, Step::NSUserInterfaceLayoutOrientationHorizontal, Step::NSLayoutAttributeCenterY, spacing)
      def column(*views, spacing: 8) = stack(views, Step::NSUserInterfaceLayoutOrientationVertical, Step::NSLayoutAttributeLeading, spacing)

      def stack(views, orientation, alignment, spacing)
        Step::NSStackView.stack_view_with_views(views).tap do |stack|
          stack.orientation = orientation
          stack.alignment = alignment
          stack.spacing = spacing
        end
      end

      def button(title, target, action) = Step::NSButton.button_with_title(title, target:, action:)

      def symbol_button(symbol, meaning, target, action)
        Step::NSButton.button_with_image(symbol(symbol, meaning), target:, action:).tap { |button| button.tool_tip = meaning }
      end

      def width(view, points) = view.tap { view.width_anchor.constraint_equal_to_constant(points).active = true }
      def height(view, points) = view.tap { view.height_anchor.constraint_equal_to_constant(points).active = true }

      # A flexible space, which pushes what comes after it to the other end.
      def space = Step::NSView.new.tap { |view| view.set_content_hugging_priority(1.0, for_orientation: Step::NSLayoutConstraintOrientationHorizontal) }

      def scroll(view, border: false)
        Step::NSScrollView.new.tap do |scroll|
          scroll.document_view = view
          scroll.has_vertical_scroller = true
          scroll.autohides_scrollers = true
          scroll.draws_background = false
          scroll.border_type = border ? Step::NSBezelBorder : Step::NSNoBorder
        end
      end

      # Puts a view inside another, as far from each edge as `margin` says. One that isn't to
      # stretch keeps its height, and stays at the top. `below` is the margin at the foot.
      def fill(outer, inner, margin: 0, below: margin, stretch: true)
        room = outer.safe_area_layout_guide
        foot = room.bottom_anchor
        pin(outer, inner, [
          inner.leading_anchor.constraint_equal_to_anchor(room.leading_anchor, constant: margin),
          inner.trailing_anchor.constraint_equal_to_anchor(room.trailing_anchor, constant: -margin),
          inner.top_anchor.constraint_equal_to_anchor(room.top_anchor, constant: margin),
          stretch ? inner.bottom_anchor.constraint_equal_to_anchor(foot, constant: -below) : inner.bottom_anchor.constraint_less_than_or_equal_to_anchor(foot, constant: -below)
        ])
      end

      # Puts a view in the middle of another.
      def center(outer, inner)
        pin(outer, inner, [inner.center_x_anchor.constraint_equal_to_anchor(outer.safe_area_layout_guide.center_x_anchor), inner.center_y_anchor.constraint_equal_to_anchor(outer.safe_area_layout_guide.center_y_anchor)])
      end

      # Puts a view inside another up to its edges, under the toolbar and the sidebar too.
      def cover(outer, inner)
        pin(outer, inner, [inner.leading_anchor.constraint_equal_to_anchor(outer.leading_anchor), inner.trailing_anchor.constraint_equal_to_anchor(outer.trailing_anchor),
                           inner.top_anchor.constraint_equal_to_anchor(outer.top_anchor), inner.bottom_anchor.constraint_equal_to_anchor(outer.bottom_anchor)])
      end

      def pin(outer, inner, constraints)
        inner.translates_autoresizing_mask_into_constraints = false
        outer.add_subview(inner)
        Step::NSLayoutConstraint.activate_constraints(constraints)
        outer
      end

      # A window with what a view controller shows. With a `size`, it has that and its toolbar before
      # its content, which AppKit would otherwise lay out anew for each of them.
      def window(controller, size: nil, toolbar: nil, style: 0)
        return outlives_closing(Step::NSWindow.window_with_content_view_controller(controller)) unless size

        style |= Step::NSWindowStyleMaskTitled | Step::NSWindowStyleMaskClosable | Step::NSWindowStyleMaskMiniaturizable | Step::NSWindowStyleMaskResizable
        window = outlives_closing(Step::NSWindow.alloc.init_with_content_rect(Step::CGRect[0, 0, size.width, size.height], style_mask: style, backing: Step::NSBackingStoreBuffered, defer: false))
        window.toolbar = toolbar if toolbar
        controller.view.frame_size = size
        window.content_view_controller = controller
        window
      end

      # Each window goes through here. Ruby releases it once nothing uses it, so AppKit mustn't
      # release it as it closes. Apple's page on `isReleasedWhenClosed` asks that of a program
      # whose references are counted for it, and says that a panel never does.
      def outlives_closing(window) = window.tap { window.released_when_closed = false }

      # A window that only says something, with a title and nothing to close it by. It is as
      # large as what is in it.
      def news(title, content)
        size = content.fitting_size
        outlives_closing(Step::NSWindow.alloc.init_with_content_rect(Step::CGRect[0, 0, size.width, size.height], style_mask: Step::NSWindowStyleMaskTitled, backing: Step::NSBackingStoreBuffered, defer: false)).tap do |window|
          window.content_view = content
          window.title = title
          window.center
        end
      end

      # A cell of a table with a text, which the table uses again for another row.
      def cell(table, name, text)
        cell = table.make_view_with_identifier(name, owner: nil) || new_cell(name)
        cell.text_field.string_value = text
        cell
      end

      # A table with a screen full of rows needs some 200 of these at once, so they have as few
      # messages as they can, and no constraints: the text keeps its height, in the middle.
      def new_cell(name)
        label = Step::NSTextField.label_with_string(" ")
        label.line_break_mode = Step::NSLineBreakByTruncatingTail
        # Beside the pointer, a text that a narrow column cuts off shows whole.
        label.allows_expansion_tool_tips = true
        height = label.frame.size.height
        label.frame = Step::CGRect[2, 0, 96, height]
        label.autoresizing_mask = Step::NSViewWidthSizable | Step::NSViewMinYMargin | Step::NSViewMaxYMargin
        Step::NSTableCellView.alloc.init_with_frame(Step::CGRect[0, 0, 100, height]).tap do |cell|
          cell.identifier = name
          cell.add_subview(label)
          cell.text_field = label
        end
      end

      def symbol(name, meaning) = Step::NSImage.image_with_system_symbol_name(name, accessibility_description: meaning)

      def color(color) = Step::NSColor.color_with_srgb_red(color.red, green: color.green, blue: color.blue, alpha: 1.0)

      # The amounts of red, green, and blue in a color that somebody chose, in whatever color space.
      def amounts(color) = color.color_using_color_space(Step::NSColorSpace.s_rgb_color_space).then { |rgb| [rgb.red_component, rgb.green_component, rgb.blue_component] }
    end

    # A view whose content begins at its top, for what scrolls.
    class TopDown < Step::NSView
      def flipped? = true
    end
  end
end
