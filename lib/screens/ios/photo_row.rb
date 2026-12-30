# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "photo_choice"

module Bakery
  module IOS
    # The row of an order's sheet for its photo: where another comes from, and while one is on
    # its way, how far that is, and a button to stop it. It answers what a Field does.
    class PhotoRow
      attr_reader :cell

      # `controller` changes the draft, and `photo` is the controller and the view model of its photo. `screen` gives the
      # screen to show the library, the camera, or the files over. The block has the sheet show a change.
      def initialize(controller, photo, screen, &change)
        @photo = photo
        @screen = screen
        @choice = PhotoChoice.new(&PhotoRow.bringing(controller, change))
        @remove = Kit.action(Named[:orders, :remove_photo], "trash", destructive: true, &PhotoRow.removing(controller, change))
        @choose = button
        @choose.shows_menu_as_primary_action = true
        @bar = C::UIProgressView.alloc.init_with_progress_view_style(C::UIProgressViewStyleDefault)
        @coming = Kit.stack([Kit.label(Named[:orders, :getting_the_photo], C::UIFontTextStyleSubheadline), @bar, stop_button(PhotoRow.stopping(controller, change))], spacing: 4.0)
        @trouble = Kit.label("", C::UIFontTextStyleSubheadline, color: C::UIColor.system_red_color)
        lay_out
      end

      # Made here, since UIKit has the blocks of the buttons, and one made with the row would hold it.
      def self.bringing(controller, change) = ->(chosen) { change.call { controller.bring_photo(chosen) } }
      def self.removing(controller, change) = ->(_action) { change.call { controller.remove_photo } }
      def self.stopping(controller, change) = ->(_action) { change.call { controller.stop_photo } }

      def show(draft, large: false)
        @top.axis = large ? C::UILayoutConstraintAxisVertical : C::UILayoutConstraintAxisHorizontal
        @choose.set_title(draft.photo ? Named[:orders, :change] : Named[:orders, :add], for_state: C::UIControlStateNormal)
        @choose.menu = @choice.menu(@screen, *(@remove if draft.photo))
        photo = Kit.looked(@photo)
        show_coming(photo.coming)
        @trouble.text = photo.trouble.to_s
        @trouble.hidden = photo.trouble.nil?
      end

      private

      def button = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)

      def stop_button(stopping)
        stop = button
        stop.set_title(Named[:orders, :stop], for_state: C::UIControlStateNormal)
        stop.accessibility_label = Named[:orders, :stop_getting_the_photo]
        Kit.on_change(stop, C::UIControlEventPrimaryActionTriggered, &stopping)
      end

      def show_coming(chosen)
        @coming.hidden = chosen.nil?
        @bar.observed_progress = chosen&.progress
      end

      def lay_out
        @choose.accessibility_label = Named[:orders, :photo]
        @top = Kit.row([Kit.label(Named[:orders, :photo]), @choose])
        @choose.set_content_hugging_priority(C::UILayoutPriorityRequired, for_axis: C::UILayoutConstraintAxisHorizontal)
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.selection_style = C::UITableViewCellSelectionStyleNone
        Kit.fill(cell.content_view, Kit.stack([@top, @coming, @trouble]), cell.content_view.layout_margins_guide)
      end
    end
  end
end
