# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # A flavor, to change or to add: what a tier of it takes, what is in it that somebody can
    # be allergic to, and how it is made.
    class FlavorSheet
      attr_reader :sheet, :name, :inches, :contains, :lines, :method

      # `filling` is what House#recipe gives. The block gets the flavor's id once somebody is done.
      def initialize(filling, &done)
        @controller, @recipe, parts = filling
        @names = parts.fetch(:contains)
        @controller.look
        recipe = @recipe
        @name = TextField.with(recipe.name, example: Named[:recipes, :vanilla], width: 200) { show }
        @inches = NumberField.typed(recipe.inches, width: 50, says: Named[:recipes, :inches_of_the_tier_that_the]) { show }
        @contains = Picks.new(Named[:recipes, :contains], -> { @names }, width: 250, example: Named[:recipes, :such_as_milk]) { show }.tap(&:show)
        @brought = Build.explanation("", 380)
        @news = Build.explanation("", 380)
        [@brought, @news].each { |text| text.text_color = Step::NSColor.secondary_label_color }
        @lines = RecipeLines.new(recipe) { show }
        @method = TextArea.sized(420, 90, says: Named[:recipes, :method_with_a_step_on_each])
        method.string = recipe.steps
        @sheet = Sheet.new(recipe.title, form, done: recipe.done) { write_down(&done) }
        show
      end

      def open_on(window) = sheet.open_on(window, name)

      private

      def form
        Build.form({ Named[:recipes, :name] => name, Named[:recipes, :for_a_tier_of] => Build.row(inches, Build.note(Named[:recipes, :inches_or_nothing])), Named[:recipes, :it_takes] => Build.column(lines.view, @news, spacing: 6), Named[:recipes, :contains] => Build.column(@brought, contains.view, spacing: 6), Named[:recipes, :method] => method.framed }, tops: { Named[:recipes, :it_takes] => 6, Named[:recipes, :contains] => 0, Named[:recipes, :method] => 0 })
      end

      # Says what the recipe comes to, and why it isn't done yet.
      def show
        return unless sheet

        read
        @controller.look
        lines.show(@recipe.lines)
        @news.string_value = @recipe.news
        @news.hidden = @news.string_value.empty?
        @brought.string_value = @recipe.known_contents
        sheet.ready(@recipe.trouble.nil?, why: @recipe.trouble)
      end

      def read
        @controller.name(name.text)
        @controller.lines(lines.read)
        @controller.inches(inches.text)
        @controller.steps(method.string.to_s)
      end

      def write_down
        read
        @names.first.choose(contains.chosen)
        @controller.write_down
        yield @recipe.written if block_given?
      end
    end

    # What a tier takes, with a line for each ingredient and an empty one for another.
    class RecipeLines
      # The lines that show at once. Each takes AppKit some milliseconds, so the sheet opens with these, and
      # gets the others in the turns after that.
      SHOWN = 7

      attr_reader :view, :rows

      # `recipe` is a RecipeForm. The block hears of each change.
      def initialize(recipe, &changed)
        @names = recipe.ingredients
        @changed = changed
        @rows = []
        # The lines that have no row yet.
        @later = recipe.lines
        @complete = false
        @stack = Build.column(spacing: 6)
        page = TopDown.new
        @view = Build.height(Build.width(Build.scroll(page), 420), SHOWN * 30)
        Build.fill(page, @stack, margin: 2)
        page.width_anchor.constraint_equal_to_anchor(view.content_view.width_anchor, multiplier: 1).active = true
        page.translates_autoresizing_mask_into_constraints = false
        nil while rows.size < SHOWN && add_next
        Step::NSTimer.scheduled_timer_with_time_interval(0, repeats: true) { |timer| add_next || timer.invalidate } unless @complete
      end

      # What somebody typed in each line, as the controller takes it.
      def read = rows.map(&:read) + @later.map { |line| line.to_h.slice(:name, :amount, :unit) }

      # Shows what became of the lines, a RecipeLine for each.
      def show(lines) = rows.zip(lines).each { |row, line| row.show(line, last: row.equal?(rows.last)) if line }

      private

      def add(line)
        row = RecipeRow.new(line, @names) { |changed| changed ? change : drop(row) }
        rows << row
        @stack.add_arranged_subview(row.view)
      end

      # Makes the row of the next line, or an empty one after the last. Returns whether there is more to
      # make.
      def add_next
        return false if @complete

        @complete = @later.empty?
        add(@later.shift)
        !@complete
      end

      # There is always an empty line to go on with.
      def change
        nil while add_next
        add(nil) unless rows.last&.blank?
        @changed.call
      end

      def drop(row)
        rows.delete(row)
        row.view.remove_from_superview
        change
      end
    end

    # A line of a recipe: an ingredient, by a name that the pantry knows or a new one, and how
    # much a tier takes.
    class RecipeRow < Step::NSObject
      attr_reader :view, :name, :amount, :unit

      # `line` is a RecipeLine, or nil for an empty one. The block gets true when somebody changes it, and false when they take it away.
      def initialize(line, names, &heard)
        super()
        @heard = heard
        @name = Choice.of(names, line&.name.to_s, width: 190, says: Named[:recipes, :ingredient], example: Named[:recipes, :another_ingredient]) { heard.call(true) }
        @amount = NumberField.typed(line&.amount.to_s, width: 64, says: Named[:recipes, :amount_for_a_tier]) { heard.call(true) }
        @unit = TextField.with(line&.unit.to_s, width: 56, example: Named[:recipes, :unit], says: Named[:recipes, :unit_of_a_new_ingredient]) { heard.call(true) }
        @known = Build.width(Build.label(""), 56)
        @remove = Build.symbol_button("minus.circle", Named[:recipes, :remove_from_the_recipe], self, :take_away)
        @remove.bordered = false
        @view = Build.row(name, amount, @known, unit, @remove)
        show(line, last: line.nil?)
      end

      def read = { name: name.text, amount: amount.text, unit: unit.text }
      def blank? = name.text.empty? && amount.text.empty?
      def take_away(_sender) = @heard.call(false)

      # The pantry has a unit for what it knows, and asks for that of something new.
      def show(line, last:)
        fresh = line&.fresh || false
        counts = line&.unit.to_s
        @known.hidden = fresh
        unit.hidden = !fresh
        @known.string_value = fresh ? "" : counts
        amount.unit = counts
        @remove.hidden = last
      end
    end
  end
end
