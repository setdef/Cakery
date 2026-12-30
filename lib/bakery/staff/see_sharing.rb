# frozen_string_literal: true

require_relative "output"
require_relative "share_bakery"

module Bakery
  # Somebody looks at how the bakery is shared with their devices, or with others.
  class SeeSharing
    # `share` is a ShareBakery, and `output` answers _SharingOutput.
    def initialize(share, output)
      @share = share
      @output = output
    end

    def look = @output.sharing(Output::Sharing.new(news: @share.news, headline: @share.headline, only_to_look: @share.only_to_look?, busy: @share.busy?, longest_look: @share.longest_look))

    # Looks for what is new, for somebody who asked. The block hears once that `output` was told: that what was there is here, or why it
    # isn't.
    def look_now
      @giving_up = @share.ask_for_news do |why|
        @output.looked(why, up_to_date: @share.up_to_date?)
        yield
      end
    end

    # Waits for that no longer, once ShareBakery#longest_look has gone by.
    def give_up = @giving_up&.call

    # Begins to share. The block hears once that the bakery can be shown, and `output` how somebody has to choose to begin, as
    # ShareBakery#start says, or nil where they don't.
    def start
      @share.start do |choice|
        @output.beginning(choice)
        yield
      end
    end
  end
end
