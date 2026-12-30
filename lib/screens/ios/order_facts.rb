# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "order_actions"

module Bakery
  module IOS
    # The rows of an order's screen: its cake and what comes next, then what somebody
    # at the counter asks about it.
    class OrderFacts < C::NSObject
      adopt :UITableViewDataSource

      # `number` is the id of the order.
      def initialize(number, actions)
        super()
        @number = number
        @actions = actions
      end

      # Lets go of the order, which leads to all of the bakery. The buttons in the rows have blocks that
      # hold this, and UIKit keeps the rows for a while.
      def let_go = @page = @order = @photo = @actions = @sections = nil

      # UIKit asks this first as it reads the rows, and for each of them after that, so what they
      # are is found out here.
      def number_of_sections_in_table_view(_table)
        @sections = nil
        sections.size
      end

      # The other methods of the protocol start with tableView:, so in Ruby they are one.
      def table_view(table, number_of_rows_in_section: nil, cell_for_row_at_index_path: nil, title_for_header_in_section: nil)
        return sections.values[number_of_rows_in_section].size if number_of_rows_in_section
        return sections.keys[title_for_header_in_section] if title_for_header_in_section

        @large = Kit.large_text?(table)
        @low = table.trait_collection.vertical_size_class == C::UIUserInterfaceSizeClassCompact
        sections.values[cell_for_row_at_index_path.section][cell_for_row_at_index_path.row].call
      end

      private

      # Each section's title, and what makes the cell of each of its rows.
      def sections = @sections ||= find_sections

      def find_sections
        @page = @actions.page(@number)
        @order = @page.now
        @photo = @actions.photo(@number)
        facts = @page.facts.transform_values { |texts| texts.map { |name, text| fact(name, text) } }
        { nil => [-> { glance }, *@page.warnings.map { |words| -> { warning(words) } }], **facts.slice(Named[:orders, :customer]), **(@photo.bytes || @photo.to_come ? { Named[:orders, :photo] => [-> { photo }] } : {}), **facts.except(Named[:orders, :customer]), Named[:orders, :bill] => bill }
      end

      # What it costs, what was paid, and what is left, with a row to take it.
      def bill
        rows = @page.bill.map { |one| fact(one.reason, one.amount) }
        rows << -> { money } if @order.open && @order.may_change
        rows << -> { paid } unless @order.canceled
        rows
      end

      def money
        look = C::UIButtonConfiguration.plain_button_configuration
        look.title = @order.settling
        button = C::UIButton.button_with_configuration(look, primary_action: nil)
        Kit.on_change(button, C::UIControlEventPrimaryActionTriggered, &paying)
        cell.tap { |row| Kit.fill(row.content_view, button, row.content_view.layout_margins_guide) }
      end

      # What the buttons do. UIKit has each block as long as its button, so none is made where that is.
      def paying = ->(_action) { @actions.pay(@number) }
      def advancing = ->(action) { @actions.advance(@number, action.sender) }
      def reinstating = ->(_action) { @actions.reinstate(@number) }
      def settling = ->(action) { @actions.mark_as_paid(@number, action.sender.on?) }

      # Another device can have the picture, and this one not yet.
      def photo
        row = bare
        if @photo.to_come
          wait = C::UIActivityIndicatorView.alloc.init_with_activity_indicator_style(C::UIActivityIndicatorViewStyleMedium)
          wait.start_animating
          Kit.fill(row.content_view, Kit.stack([wait, centered(Named[:orders, :waiting_for_the_photo], C::UIFontTextStyleFootnote, C::UIColor.secondary_label_color)]), row.content_view.layout_margins_guide)
        else
          picture = C::UIImageView.alloc.init_with_image(C::UIImage.image_with_data(@photo.bytes))
          picture.content_mode = C::UIViewContentModeScaleAspectFit
          picture.accessibility_label = Named[:orders, :photo_for_the_order]
          picture.is_accessibility_element = true
          Kit.fill(row.content_view, Kit.size(picture, height: 240.0), row.content_view.layout_margins_guide)
        end
        row
      end

      def cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)

      def fact(name, value)
        lambda do
          content = C::UIListContentConfiguration.value_cell_configuration
          content.text = name
          content.secondary_text = value
          cell.tap { |row| row.content_configuration = content }
        end
      end

      # Whose cake it is, when they come for it, and the button for what comes next. They stand beside
      # the cake on an iPhone held sideways, where nobody would see the button under it.
      def glance
        line = @order.line
        pickup = centered(line.pickup, C::UIFontTextStyleBody, C::UIColor.secondary_label_color)
        words = Kit.stack([centered(line.customer, C::UIFontTextStyleTitle1), pickup, next_act], spacing: 6.0)
        words.set_custom_spacing(16.0, after_view: pickup)
        parts = [Kit.size(CakeView.for(line.look), height: 190.0), words]
        parts = @low ? Kit.row(parts, spacing: 16.0).tap { |both| both.distribution = C::UIStackViewDistributionFillEqually } : Kit.stack(parts, spacing: 6.0)
        row = bare
        Kit.fill(row.content_view, parts, row.content_view.layout_margins_guide)
        row
      end

      def centered(words, style, color = C::UIColor.label_color)
        Kit.label(words, style, color:).tap { |label| label.text_alignment = C::NSTextAlignmentCenter }
      end

      def next_act
        return reinstate if @order.canceled

        hindrance = @order.hindrance
        look = C::UIButtonConfiguration.filled_button_configuration
        look.title = (@large && @order.short_act) || @order.act || @order.line.stage
        look.subtitle = hindrance if hindrance && @order.act
        look.button_size = C::UIButtonConfigurationSizeLarge
        look.corner_style = corners
        button = C::UIButton.button_with_configuration(look, primary_action: nil)
        button.accessibility_label = [@order.act || @order.line.stage, *hindrance].join(", ")
        button.enabled = hindrance.nil?
        Kit.on_change(button, C::UIControlEventPrimaryActionTriggered, &advancing)
      end

      def reinstate
        look = C::UIButtonConfiguration.tinted_button_configuration
        look.title = @order.cancel_act
        look.subtitle = @order.hindrance
        look.corner_style = corners
        button = C::UIButton.button_with_configuration(look, primary_action: nil)
        button.enabled = @order.may_change
        Kit.on_change(button, C::UIControlEventPrimaryActionTriggered, &reinstating)
      end

      # A button with several lines of the largest text isn't the shape of a capsule any more.
      def corners = @large ? C::UIButtonConfigurationCornerStyleLarge : C::UIButtonConfigurationCornerStyleCapsule

      # A row that is only what is in it.
      def bare = cell.tap { |row| row.background_configuration = C::UIBackgroundConfiguration.clear_configuration }

      def warning(words)
        content = C::UIListContentConfiguration.cell_configuration
        content.text = words
        content.image = Kit.symbol("exclamationmark.triangle.fill")
        content.image_properties.tint_color = C::UIColor.system_orange_color
        cell.tap { |row| row.content_configuration = content }
      end

      def paid
        control = C::UISwitch.new
        control.on = @order.paid
        control.enabled = @order.payable
        control.accessibility_label = Named[:orders, :paid]
        Kit.on_change(control, &settling)
        content = C::UIListContentConfiguration.cell_configuration
        content.text = Named[:orders, :paid]
        cell.tap do |row|
          row.content_configuration = content
          row.accessory_view = control
        end
      end
    end
  end
end
