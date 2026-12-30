# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # What the large cake stands on. The arrow keys go from cake to cake, and Escape back to all.
    class CakeStage < Step::NSView
      KEYS = { "\uF702" => :back, "\uF703" => :forward, "\e" => :leave }.freeze

      # The block hears which way somebody goes.
      attr_writer :heard

      def accepts_first_responder = true
      def key_down(event) = KEYS[event.characters]&.then { |way| @heard.call(way) || true } || super
    end

    # The counter that the large cake stands on, `foot` above the bottom.
    class CounterView < Step::NSView
      attr_accessor :foot
      # Presents the counter.
      attr_writer :scenery

      def flipped? = true

      def draw_rect(_dirty)
        dark = [Step::NSAppearanceNameDarkAqua, Step::NSAppearanceNameAqua]
        found = effective_appearance.best_match_from_appearances_with_names(dark)
        context = Step::NSGraphicsContext.current_context&.cg_context
        size = bounds.size
        Painter.paint(context, @scenery.present(size.width, size.height, size.height - foot, dark: found == dark.first))
      end
    end

    # One of the cakes, large, on the counter, with buttons of glass over it.
    class OneCake < Step::NSObject
      # The room under the cake for the buttons.
      BUTTONS = 64

      attr_reader :view, :pages

      # `showpieces` answers what the buttons do, and hears of another cake. `scenery` presents the
      # counter.
      def initialize(showpieces, scenery)
        super()
        @pages = SwipedPages.new(foot: scenery.above) { showpieces.show_card }
        # The counter goes on under the sidebar and the toolbar.
        counter = Step::NSBackgroundExtensionView.new
        counter.content_view = CounterView.new.tap do |drawn|
          drawn.foot = BUTTONS + scenery.above
          drawn.scenery = scenery
        end
        @view = CakeStage.new
        view.heard = ->(way) { way == :leave ? showpieces.show_all_cakes(nil) : public_send(way, nil) }
        Build.cover(view, counter)
        # The buttons are under the cake, and not on it.
        Build.fill(view, pages.view, below: BUTTONS)
        put_at_foot(buttons(showpieces))
      end

      # Turns off what somebody who may only look can't do.
      def allow(showpieces) = @order.enabled = showpieces.validate_user_interface_item(@order)

      def cakes=(cakes)
        pages.cakes = cakes
      end

      def index = pages.index
      # The one before the first is the last.
      def show(index) = (pages.index = index % pages.cakes.size if pages.cakes.any?)
      def back(_sender) = show(index - 1)
      def forward(_sender) = show(index + 1)

      private

      # Pieces of glass that are close together flow into one.
      def buttons(showpieces)
        @order = Build.button(Named[:cakes, :order_this_cake], showpieces, "orderThisCake:")
        glasses = [[Build.symbol_button("chevron.left", Named[:cakes, :previous_cake], self, :back), Build.symbol_button("chevron.right", Named[:cakes, :next_cake], self, :forward)], [Build.button(Named[:cakes, :all_cakes], showpieces, :show_all_cakes)], [@order]]
        glasses = glasses.map { |buttons| Step::NSGlassEffectView.new.tap { |glass| glass.content_view = Build.fill(Step::NSView.new, Build.row(*buttons), margin: 8) } }
        Step::NSGlassEffectContainerView.new.tap do |container|
          container.spacing = 12
          container.content_view = Build.row(*glasses, spacing: 16)
        end
      end

      def put_at_foot(container)
        container.translates_autoresizing_mask_into_constraints = false
        view.add_subview(container)
        Step::NSLayoutConstraint.activate_constraints([container.center_x_anchor.constraint_equal_to_anchor(view.safe_area_layout_guide.center_x_anchor),
                                                       container.bottom_anchor.constraint_equal_to_anchor(view.bottom_anchor, constant: -20)])
      end
    end
  end
end
