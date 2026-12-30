# frozen_string_literal: true

module Bakery
  module ViewModels
    # What somebody can choose to hear of on this device while the app is closed: what each choice is called, what they are for, how
    # they stand, whether the app can say anything here, why nobody hears of anything, or nil, and an Ahead.
    # `due` has a Due for each thing to tell whoever is at work in the app, and `not_here` is a Notice for whoever chose an order that isn't in
    # the bakery that is open.
    class Reminders < Struct.new(:of_cakes, :of_pickups, :about, :cakes, :pickups, :possible, :refused, :why_not, :ahead, :due, :not_here)
    end

    # How long before a pickup somebody hears of it, as a number of hours.
    class Ahead < Data.define(:caption, :unit, :value)
    end

    # Something to tell whoever is at work in the app: the order that it is about, by its id, a title, a
    # text, and what they can answer, by what stands on each button. `more` stands on a button that has
    # the answers after the first.
    class Due < Data.define(:id, :order, :title, :text, :answers, :more)
    end

    # What to show of how the sharing stands: a title, what it means, the name of what somebody
    # can choose to do or nil, and whether nothing more is shared until somebody does something.
    class News < Data.define(:title, :text, :button, :urgent)
    end

    # Somebody who is in the bakery: what they are called, and what they may do, in words.
    class Colleague < Data.define(:name, :role)
    end

    # Who works in the bakery that is open. `shown` is whether a screen shows anything of this, `owner` whether whoever has this device
    # can invite others, `together` whether somebody else is in it. `title` leads there, and `spoken` says that to somebody who can't see
    # how many people the button shows. `invite` stands on the button for the system's screen, `about_inviting` is what an owner reads
    # before that, `hindrance` why it isn't possible now, or nil, and `about_ending` what they have to know before they end the sharing
    # elsewhere, or nil. `name` is what the others call whoever has this device, `nameable` whether they can say it, `nameless` whether
    # nobody can tell yet, `ask_name` what to ask them then, and `about_name` what it is for. `company` differs only when somebody comes, goes, or
    # may do something else, and not with a name. `place` is where there is the bakery of another's, or nil, and `not_invited` a Notice of why
    # nobody was invited after all.
    class People < Struct.new(:shown, :owner, :together, :title, :spoken, :about_inviting, :hindrance, :bakery, :everyone, :invite, :about_ending, :name, :nameable, :nameless, :ask_name, :about_name, :company, :place, :not_invited)
    end

    # How an owner has one bakery on all of their devices: a News, or nil where the app can't share, what somebody at work should see at
    # once, or nil, whether something is on its way to the other devices or from there, and how long to wait for word of these, in seconds.
    # `outcome` is what came of a look that somebody asked for: the News of why there is nothing new, or nil once what is new is here, which
    # `spoken` says to somebody who can't see that a list stopped turning. `beginning` is what to tell somebody who has to choose how to begin
    # a bakery, or nil.
    class Sharing < Struct.new(:news, :headline, :busy, :longest_look, :outcome, :spoken, :beginning)
    end
  end
end
