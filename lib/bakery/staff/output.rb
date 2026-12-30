# frozen_string_literal: true

module Bakery
  module Output
    # Somebody who works at the bakery: what they are called, or an empty name, whether they have this
    # device, and whether they own the bakery.
    class Worker < Data.define(:name, :here, :owner)
    end

    # What whoever has this device hears of while the app is closed: of `cakes` that are done, and of `pickups`, so many `minutes`
    # before each; whether the app can say anything here, and whether somebody `refused` that; whether the bakery is `shared` with
    # other devices; and whether some orders are of the `sample`.
    class Reminders < Data.define(:cakes, :pickups, :minutes, :possible, :refused, :shared, :sample)
    end

    # Something to tell whoever is at work in the app, by the id of the reminder and that of its order, with what they can answer.
    class Due < Data.define(:id, :order, :customer, :title, :text, :answers)
    end

    # How the bakery is shared: one of ShareBakery::KINDS, whether nothing more is shared until somebody does something, how
    # many orders have arrived, how many changes wait to go, and how many can't, and whether somebody
    # can take an order meanwhile.
    class News < Data.define(:kind, :urgent, :orders, :waiting, :stuck, :ready)
    end

    # Somebody else who is in the bakery: what they are called, or an empty name, whether it is
    # theirs, and whether they may change it.
    class Colleague < Data.define(:name, :owner, :may_change)
    end

    # Who works in the bakery, for whoever has this device: whether it is theirs, whether the app shares at all, whether they are
    # `alone` in it, whether they may change it, each Colleague, how the sharing stands while an owner can't let anybody in, or nil,
    # whether others lose the bakery when its owner ends the sharing, what they are called there, whether others can't tell who did
    # what until they have said that, and what the bakery is called. `company` has whether each of the others may change it, by their ids,
    # and `place` where there is the bakery of another's, or is nil.
    class People < Data.define(:owner, :possible, :alone, :may_change, :others, :hindrance, :ends_for_others, :name, :nameless, :bakery, :company, :place)
    end

    # How it stands with the sharing: a News, or nil where the app can't share, another that somebody at work should see at once, or nil,
    # whether they may only look at the bakery, whether something is on its way to the other devices or from there, and how long to wait for
    # word of these, in seconds.
    class Sharing < Data.define(:news, :headline, :only_to_look, :busy, :longest_look)
    end
  end
end
