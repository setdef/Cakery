# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "form_screen"
require_relative "copies"
require_relative "pieces"
require_relative "steppers"
require_relative "text_area"

module Bakery
  module IOS
    # How this bakery works, for its staff to change: its name, its prices, what it bakes
    # and what with, and how much. And what an owner does with everything it keeps.
    class Settings
      def initialize(counter)
        @counter = counter
        @house = counter.house
        @controller, @settings = @house.settings
      end

      def sheet
        page = first
        page.navigation_item.right_bar_button_item = close_button
        pages = C::UINavigationController.alloc.init_with_root_view_controller(page)
        # Every page has blocks that have this, so this can't have the pages.
        @pages = C::WeakRef.new(pages)
        pages
      end

      # Leads on to the page for another ingredient, or another flavor.
      def add_ingredient = ingredient
      def add_flavor = flavor
      # And to who is in the bakery.
      def show_people = @counter.keeping&.people&.then { |people| who_is_in_it(people) }

      private

      # A block holds the variables of the method that made it, so neither of these is made
      # where the pages are in one.
      def first = FormScreen.for(@counter, Named[:settings, :your_bakery], thing: -> { look }, follows: %i[reminders copies]) { for_whoever_it_is(first_page) }
      def close_button = Kit.bar_button(Named[:settings, :close], "xmark") { @pages.dismiss_view_controller_animated(true, completion: nil) }

      # For somebody who may only look, the fields are off, what adds or takes away something is gone,
      # and the page says why.
      def for_whoever_it_is(sections)
        why_not = @counter.at_work.why_not or return sections

        { nil => [], **sections }.map { |title, rows| [title, [*(Remark.new(why_not) if title.nil?), *rows.filter_map(&:to_look_at)]] }.to_h.reject { |_, rows| rows.empty? }
      end

      # The settings as they are now, and one of the numbers, by its name.
      def look
        @controller.look
        @settings
      end

      def setting(name) = [*@settings.work, *@settings.prices, @settings.rush].find { |one| one.name == name }

      def first_page
        look
        { Named[:settings, :bakeries] => places, nil => [text(Named[:settings, :name], ->(_settings) { @settings.name }) { |name| @controller.name(name) }, *way_to_help],
          Named[:settings, :a_day] => @settings.work.map { |setting| steps(setting) },
          Named[:settings, :prices_in_dollars] => prices,
          Named[:settings, :what_we_bake] => [Link.new(Named[:settings, :flavors], bakes.flavors.size.to_s) { go(Named[:settings, :flavors], follows: %i[orders pantry]) { flavors } }, Link.new(Named[:settings, :ingredients], shelves.shelves.size.to_s) { go(Named[:settings, :ingredients], follows: %i[orders pantry]) { ingredients } }],
          Named[:settings, :notifications] => reminders,
          Named[:settings, :calendar] => calendar,
          Named[:settings, :search] => search,
          Named[:settings, :icloud] => [*sharing, *people],
          Named[:settings, :everything_the_app_keeps] => [*copies, *sample],
          Named[:settings, :privacy] => privacy,
          Named[:settings, :developer] => for_developers }.reject { |_, rows| rows.empty? }
      end

      # Apple has every app lead to its policy.
      def privacy
        privacy = @settings.privacy
        [Remark.new(privacy.text), Link.new(privacy.title, leads: false, changes: false) { Kit.open_page(privacy.address) }]
      end

      # Whoever may only look finds it too.
      def way_to_help(title = nil, topic = nil)
        help = @counter.help
        help&.there? ? [Link.new(title || help.title, leads: false, changes: false) { help.open(topic) }] : []
      end

      def prices
        amounts = @settings.prices.map { |one| number(one.caption, ->(_settings) { Typed.write(setting(one.name).value) }) { |text| @controller.number(one.name, Typed.number(text)) } }
        [*amounts, steps(@settings.rush)]
      end

      # What somebody hears of on this device, which is theirs to choose, also for somebody who may only
      # look.
      def reminders
        controller, now = pair = @house.reminders
        controller.look
        [switch(now.of_cakes, ->(_settings) { Kit.looked(pair).cakes }, changes: false) { |on| controller.cakes(on) },
         switch(now.of_pickups, ->(_settings) { Kit.looked(pair).pickups }, changes: false) { |on| controller.pickups(on) },
         *(ahead(pair) if now.pickups), *why_not(now), Remark.new(now.about)]
      end

      def ahead(reminders)
        controller, now = reminders
        number(Named[:settings, :so_long_in, now.ahead.caption, now.ahead.unit], ->(_settings) { Typed.write(Kit.looked(reminders).ahead.value) }, changes: false) { |text| controller.ahead(Typed.number(text)) }
      end

      # What the system's search finds, which is up to whoever has this device.
      def search
        controller, search = @house.search
        show = lambda do |_thing, control|
          controller.look
          control.on = search.on
          control.enabled = search.possible
          nil
        end
        controller.look
        [Field.new(search.title, C::UISwitch.new, show:, changes: false) { |control| controller.on(control.on?) }, Remark.new(search.why_not || search.about)]
      end

      # All pickups in a calendar, which is for the owner alone.
      def calendar
        controller, calendar = pair = @house.pickup_calendar
        controller.look
        return [] unless calendar.shown

        [switch(calendar.title, ->(_settings) { Kit.looked(pair).on }, changes: false) { |on| on ? controller.turn_on { choose_calendar } : controller.turn_off },
         *(Link.new(calendar.of_calendar, calendar.calendar, changes: false) { |_cell| choose_calendar } if calendar.on && calendar.possible),
         *calendar_news(controller, calendar), Remark.new(calendar.about)]
      end

      def calendar_news(controller, calendar)
        why = calendar.why_not or return []
        way = case calendar.way_on
              when :ask then Link.new(Named[:settings, :allow_calendars], leads: false, changes: false) { controller.allow }
              when :settings then Link.new(Named[:settings, :open_settings], leads: false, changes: false) { Kit.open_settings }
              end
        [Remark.new(why), *way]
      end

      # EventKit's screens are loaded once somebody asks for them.
      def choose_calendar
        require_relative "calendar_choice"
        (@choosing = CalendarChoice.new(@pages, @house.pickup_calendar)).show
      end

      # iOS leads somebody who has refused them to where they can allow them.
      def why_not(reminders)
        why = reminders.why_not or return []
        [Remark.new(why), *(Link.new(Named[:settings, :allow_notifications], leads: false, changes: false) { Kit.open_notification_settings } if reminders.refused)]
      end

      def sharing
        share = @counter.share
        return [] unless Kit.looked(share).news

        news_row = NewsRow.new(share) do |cell|
          news = Kit.looked(share).news
          Kit.ask(news.text, cell, @pages, Named[:settings, :cancel], Kit.choice(news.button) { share.first.go_ahead }) if news.button
        end
        [news_row, Link.new(Named[:settings, :look_for_changes], leads: false, changes: false) { look_for_changes }, *way_to_help(Named[:settings, :help_with_icloud], :sharing)]
      end

      def look_for_changes = Looking.start(@counter.share, @pages)

      # The bakeries that somebody can go to, once they were let into another's.
      def places
        @counter.keeping&.places.to_a.map do |place|
          Link.new(place.name, leads: false, changes: false, chosen: place.here) { place.here || close_and { @counter.keeping.go_to(place.id) } }
        end
      end

      def close_and(&) = @pages.dismiss_view_controller_animated(true, completion: -> { yield })

      def people
        pair = @counter.keeping&.people or return []
        now = Kit.looked(pair)
        [Link.new(now.title, now.everyone.size.to_s) { who_is_in_it(pair) }]
      end

      # `pair` is the controller and the view model of who is in the bakery.
      def who_is_in_it(pair)
        go(Kit.looked(pair).title, follows: :sharing) do
          people = Kit.looked(pair)
          people.owner ? owned(pair.first, people) : joined(pair.first, people)
        end
      end

      # Who is in it. For an owner, with the way to invite others, and for whoever is in the bakery of
      # another's, with the way out.
      def owned(controller, people)
        hindrance = people.hindrance
        { Named[:settings, :in_it_now] => who(people), Named[:settings, :invite] => [Remark.new(people.about_inviting), hindrance ? Remark.new(hindrance) : invite(people), *(Remark.new(people.about_ending) if people.about_ending), *help_with_people], Named[:settings, :what_the_others_call_you] => name(controller, people) }
      end

      def joined(controller, people)
        { Named[:settings, :in_it_now] => who(people), Named[:settings, :what_the_others_call_you] => (people.nameable ? name(controller, people) : []), "" => [Link.new(Named[:settings, :leave_bakery], destructive: true, leads: false, changes: false) { |cell| leave_bakery(cell) }, *help_with_people] }.reject { |_, rows| rows.empty? }
      end

      def help_with_people = way_to_help(Named[:settings, :help_with_several_people], :people)
      def who(people) = people.everyone.map { |one| Remark.new(one.name, one.role) }
      def name(controller, people) = [text(Named[:settings, :your_name], ->(_thing) { Kit.looked([controller, people]).name }, Named[:settings, :such_as_wren]) { |name| controller.name(name) }, Remark.new(people.about_name)]
      def invite(people) = Link.new("#{people.invite}…", leads: false) { |cell| (@inviting = @counter.keeping.inviting)&.open(@pages, cell) }

      def leave_bakery(cell)
        question = @counter.keeping.before_leaving
        Kit.ask("#{question.title} #{question.text}", cell, @pages, Named[:settings, :stay], Kit.choice(Named[:settings, :leave_bakery], destructive: true) { close_and { @counter.keeping.leave } })
      end

      # Its owner alone copies a bakery.
      def copies
        keeping = @counter.keeping
        return [] unless keeping&.copyable?

        copies = keeping.copies
        [*(copies.progress ? CopyRow.new(copies) : ways_to_copy(keeping, copies)),
         Link.new(Named[:settings, :bring_back_a_copy], leads: false) { copies.choose(@pages, locked: keeping.opens_locked?) { |copy| replace_with(copy) } }, *way_to_help(Named[:settings, :help_with_copies], :copies)]
      end

      def ways_to_copy(keeping, copies)
        plain = Link.new(Named[:settings, :make_a_copy], leads: false) { keeping.make_copy }
        return plain unless keeping.lockable?

        [plain, *(Link.new(Named[:settings, :save_the_locked_copy], leads: false) { copies.save } if copies.ready?), Link.new(Named[:settings, :make_a_locked_copy], changes: true) { make_up_password(keeping) }]
      end

      def make_up_password(keeping)
        controller, shown, way = keeping.new_password
        form = -> { Kit.looked([controller, shown]) }
        # Whoever tried to lock it hears what is wrong, also when they typed nothing.
        lock = done(Named[:settings, :lock_the_copy]) { form.call.complete ? keeping.lock(way).then { nil } : shown.why_not || Named[:settings, :type_the_same_password_in_both] }
        go(Named[:settings, :lock_with_a_password], form) do
          { nil => [Remark.new(shown.question.text)],
            Named[:settings, :type_it_twice] => [password(Named[:settings, :password], :warning.to_proc) { |text| controller.first(text) }, password(Named[:settings, :the_same_again], :why_not.to_proc) { |text| controller.again(text) }],
            "" => [lock] }
        end
      end

      # A field that shows dots, with what there is to say of it under its title, after each key.
      def password(title, read)
        field = Kit.secret(Kit.text_field(Named[:settings, :password]), C::UITextContentTypeNewPassword)
        page = -> { @pages.top_view_controller.refresh }
        Field.new(title, field, show: ->(form, _control) { read.call(form) }, event: C::UIControlEventEditingChanged) do |control|
          yield control.text
          page.call
        end
      end

      # Asks first, since the copy takes the place of all that the bakery has.
      def replace_with(copy)
        question = @counter.keeping.before_bringing_back(copy)
        Kit.ask("#{question.title} #{question.text}", @pages.view, @pages, Named[:settings, :keep_what_i_have],
          Kit.choice(Named[:settings, :replace_everything], destructive: true) do
            @pages.dismiss_view_controller_animated(true, completion: -> { @counter.keeping.bring_back(copy) })
          end)
      end

      def sample
        return [] unless @settings.sample

        [Link.new(Named[:settings, :delete_the_sample], destructive: true, leads: false) do |cell|
          Kit.ask(Named[:settings, :ask_about_the_sample], cell, @pages, Named[:settings, :keep_them], Kit.choice(Named[:settings, :delete_the_sample], destructive: true) do
            @controller.delete_sample
            @pages.dismiss_view_controller_animated(true, completion: nil)
          end)
        end]
      end

      # Whoever works at the bakery has no use for it, so it takes a word as the app starts.
      def for_developers = ENV.key?("CAKERY_PIECES") ? [Link.new(Named[:settings, :uikit_in_this_app]) { go(Named[:settings, :uikit_in_this_app]) { pieces } }] : []

      # Where each of UIKit's pieces is, by Apple's name.
      def pieces
        { Named[:settings, :in_the_app] => PIECES.map { |name, (place, file)| Link.new(name, nil, leads: false, changes: false) { |_cell| Kit.tell(@pages, name, Named[:settings, :where_a_piece_is, place, file]) } },
          Named[:settings, :left_out] => LEFT_OUT.map { |name, reason| Link.new(name, nil, leads: false, changes: false) { |_cell| Kit.tell(@pages, name, reason) } } }
      end

      def flavors
        shown = bakes
        { nil => shown.flavors.map { |one| Link.new(one.name, one.contains) { flavor(one.id) } }, "" => to_add(shown.nothing, Link.new(Named[:settings, :add_a_flavor], leads: false) { flavor }) }
      end

      # The page of a flavor or an ingredient, by its id, where each change counts at once, as
      # far as it makes sense, or of a new one, which counts once somebody adds it. `form` gives the controller, the view model,
      # and the parts of a form for an id. The block gets what makes the view model as it is now, and what changes the form: that
      # gets a block for the controller and the parts, and gives the view model. A third gives what people can be allergic to.
      def page(kind, id, form)
        fresh = form.call(nil) unless id
        now = -> { Kit.looked(fresh || form.call(id)) }
        change = lambda do |&act|
          controller, shown, parts = fresh || form.call(id)
          act.call(controller, parts)
          controller.look
          # Somebody can have taken it away while they still typed.
          controller.write_down if id && !shown.new && shown.trouble.nil?
          shown
        end
        allergens = -> { Kit.looked((fresh || form.call(id)).last.fetch(:contains)).all }
        go(Named[:settings, id ? kind : :"new_#{kind}"], now) { yield(now, change, allergens).reject { |_, rows| rows.empty? } }
      end

      # Adds what somebody filled in, or says what it lacks.
      def add(now, change)
        done(now.call.done) { now.call.trouble || change.call { |controller, _parts| controller.write_down }.then { nil } }
      end

      # A row to choose once a page is filled in. The block does it, or gives why it can't.
      def done(title)
        Link.new(title, leads: false) do |_cell|
          # What somebody is still typing counts too.
          @pages.view.end_editing(true)
          trouble = yield
          trouble ? Kit.tell(@pages, Named[:settings, :not_yet], trouble) : @pages.pop_view_controller_animated(true)
        end
      end

      def flavor(id = nil)
        page(:flavor, id, ->(one) { @house.recipe(one) }) do |now, change, allergens|
          { nil => [text(Named[:settings, :name], :name.to_proc) { |name| change.call { |form| form.name(name) } }],
            Named[:settings, :contains] => [*allergens.call.map { |allergen| in_flavor(change, allergen) }, other(change)],
            Named[:settings, :what_a_tier_takes] => [*now.call.lines.map { |line| taken(line, change) }, Link.new(Named[:settings, :add_an_ingredient], leads: false) { add_line(now, change) },
                                    number(Named[:settings, :for_a_round_tier_of_in], :inches.to_proc) { |inches| change.call { |form| form.inches(inches) } }],
            Named[:settings, :method_with_a_step_on_each] => [method_of(now, change)],
            "" => id ? stop_baking(id) : [add(now, change)] }
        end
      end

      def method_of(now, change)
        area = TextArea.with(now.call.steps, when_left: true) { |text| change.call { |form| form.steps(text) } }
        Field.new(Named[:settings, :method], area, show: ->(_form, _area) {}, wide: true)
      end

      # Asks for something that nobody was allergic to before.
      def other(change)
        Link.new(Named[:settings, :other], leads: false) do |_cell|
          Kit.ask_words(@pages, Named[:settings, :what_else_it_contains], Named[:settings, :such_as_kiwi]) do |text|
            change.call { |_form, parts| parts.fetch(:contains).first.add(text) }
            @pages.top_view_controller.make
          end
        end
      end

      def stop_baking(id)
        bakes(id).droppable ? [Link.new(Named[:settings, :stop_baking_it], destructive: true, leads: false) { leave { @house.recipes.first.drop(id) } }] : []
      end

      # What an ingredient brings along isn't up to the recipe.
      def in_flavor(change, allergen)
        show = lambda do |form, control|
          brought = form.brought.include?(allergen)
          chosen = form.contains.include?(allergen)
          control.enabled = chosen || !brought
          control.on = chosen || brought
          Named[:settings, :in_an_ingredient] unless control.enabled?
        end
        Field.new(allergen, C::UISwitch.new, show:) { |_control| change.call { |_form, parts| parts.fetch(:contains).first.toggle(allergen) } }
      end

      # How much a tier takes of an ingredient. An empty amount takes it out of the recipe.
      def taken(line, change)
        number([line.name, line.unit].reject(&:empty?).join(", in "), ->(form) { form.lines.find { |one| one.name == line.name }&.amount.to_s }, unit: line.unit) { |text| change.call { |form| form.take(line.name, text) } }
      end

      # A page for another ingredient of a flavor, which the pantry can lack yet.
      def add_line(now, change)
        line = { name: "", amount: "", unit: "" }
        go(Named[:settings, :another_ingredient], -> { line }) do
          { nil => [text(Named[:settings, :name], ->(it) { it[:name] }, now.call.ingredients.first(3).join(", ")) { |name| line[:name] = name },
                    number(Named[:settings, :amount_for_a_tier], ->(it) { it[:amount] }) { |amount| line[:amount] = amount },
                    text(Named[:settings, :unit_if_it_is_new_to], ->(it) { it[:unit] }, Named[:settings, :such_as_lb]) { |unit| line[:unit] = unit }],
            "" => [done(Named[:settings, :add_to_recipe]) { change.call { |form| form.add(line) }.refusal }] }
        end
      end

      # The ViewModels::RecipesList, as it is now, with a flavor selected or none.
      def bakes(id = nil)
        controller, shown = @house.recipes
        controller.look(id)
        shown
      end

      # The ViewModels::PantryList, as the shelves are now.
      def shelves
        controller, shown = @house.pantry
        controller.look
        shown
      end

      def ingredients
        shown = shelves
        { nil => shown.shelves.map { |one| Link.new(one.name, one.place) { ingredient(one.id) } }, "" => to_add(shown.nothing, Link.new(Named[:settings, :add_an_ingredient], leads: false) { ingredient }) }
      end

      # The row to add another by. While there are none, what every bakery begins with can come back, unless
      # they are on their way.
      def to_add(nothing, row)
        return [row] unless nothing
        return [Remark.new(nothing.title, nothing.text)] if nothing.waits

        [row, Link.new(nothing.name(:put_back), nothing.text, leads: false) { leave { @house.at_work.first.put_back_beginnings } }]
      end

      def ingredient(id = nil)
        page(:ingredient, id, ->(one) { @house.ingredient(one) }) do |now, change, allergens|
          { nil => [text(Named[:settings, :name], :name.to_proc) { |name| change.call { |form| form.name(name) } }, text(Named[:settings, :unit], :unit.to_proc, Named[:settings, :such_as_lb]) { |unit| change.call { |form| form.unit(unit) } }],
            Named[:settings, :its_shelf] => [text(Named[:settings, :where_it_is], :place.to_proc, Named[:settings, :storeroom_bins]) { |place| change.call { |form| form.place(place) } }, number(Named[:settings, :room_for], :room.to_proc) { |room| change.call { |form| form.room(room) } }],
            Named[:settings, :contains] => in_ingredient(allergens, change), Named[:settings, :comes_in] => packages(now, change),
            "" => id ? off_the_shelves(id, now) : [add(now, change)] }
        end
      end

      def off_the_shelves(id, now) = now.call.droppable ? [Link.new(Named[:settings, :take_it_off_the_shelves], destructive: true, leads: false) { leave { @house.ingredient(id).first.drop } }] : []

      # Until somebody touches one of the switches, nobody has said what the ingredient contains.
      def in_ingredient(allergens, change)
        [switch(Named[:settings, :none_of_these], :harmless.to_proc) { |on| change.call { |form| form.harmless(on) } },
         *allergens.call.map { |allergen| switch(allergen, ->(form) { form.contains.include?(allergen) }) { |_on| change.call { |_form, parts| parts.fetch(:contains).first.toggle(allergen) } } }, other(change)]
      end

      def packages(now, change)
        [*now.call.packages.each_with_index.map { |line, at| Link.new(line.several.capitalize, Named[:settings, :each_holds, line.holds, now.call.unit]) { package(now, change, at) } },
         Link.new(Named[:settings, :add_a_package], leads: false) { package(now, change) }]
      end

      # A package of an ingredient: the one at a place among them, or a new one. It counts once
      # somebody is done.
      def package(now, change, at = nil)
        draft = at ? now.call.packages.fetch(at).to_h : { one: "", several: "", holds: "" }
        go(at ? Named[:settings, :package] : Named[:settings, :new_package], -> { draft }) do
          { nil => [text(Named[:settings, :one_of_them], ->(it) { it[:one] }, Named[:settings, :such_as_bag]) { |one| draft[:one] = one }, text(Named[:settings, :several_of_them], ->(it) { it[:several] }, Named[:settings, :such_as_bags]) { |several| draft[:several] = several },
                    number(now.call.unit.empty? ? Named[:settings, :one_holds] : Named[:settings, :so_long_in, Named[:settings, :one_holds], now.call.unit], ->(it) { it[:holds] }, unit: now.call.unit) { |holds| draft[:holds] = holds }],
            "" => [done(at ? Named[:settings, :done] : Named[:settings, :add_package]) { change.call { |form| form.put_package(draft, at) }.refusal },
                   *(Link.new(Named[:settings, :remove_package], destructive: true, leads: false) { |_cell| leave { change.call { |form| form.remove_package(at) } } } if at)] }
        end
      end

      def go(title, thing = -> {}, follows: nil, &sections)
        @pages.push_view_controller(FormScreen.for(@counter, title, thing:, follows:) { for_whoever_it_is(sections.call) }, animated: true)
      end

      def leave
        yield
        @pages.pop_view_controller_animated(true)
      end

      def text(title, read, example = "", &change)
        field = Kit.text_field(example)
        show = lambda do |thing, control|
          control.text = read.call(thing) unless control.editing?
          nil
        end
        Field.new(title, field, show:, event: C::UIControlEventEditingDidEnd) { |control| change.call(control.text) }
      end

      # A number, which goes as a text to the form that it is in, and comes from there as one.
      def number(title, read, unit: nil, changes: true, &change)
        field = Kit.number_field(unit:)
        show = lambda do |thing, control|
          control.text = read.call(thing) unless control.editing?
          nil
        end
        Field.new(title, field, show:, event: C::UIControlEventEditingDidEnd, changes:) { |control| change.call(control.text) }
      end

      def steps(one)
        stepper = Steppers.take(one.lowest, one.highest, step: one.step)
        show = lambda do |_thing, control|
          now = setting(one.name)
          control.value = now.value
          now.words
        end
        Field.new(one.caption, stepper, show:) { |control| @controller.number(one.name, control.value.to_i) }
      end

      def switch(title, read, changes: true, &change)
        Field.new(title, C::UISwitch.new, show: ->(thing, control) { control.on = read.call(thing) }, changes:) { |control| change.call(control.on?) }
      end
    end
  end
end
