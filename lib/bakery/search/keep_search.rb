# frozen_string_literal: true

require "digest"
require "json"
require "securerandom"
require_relative "help_entries"
require_relative "search_entries"
require_relative "search_part"

module Bakery
  # Keeps the system's search of one device in step with the bakeries that the device has. It
  # begins without a question, and whoever has the device can turn it off.
  #
  # It is a mirror, as the reminders are. What a search should have is worked out from the orders,
  # and a record on the device says what it has: each identifier with a digest of what was sent, and
  # no words of anybody's. So no act has to remember what it makes wrong. There are years of orders,
  # so all of the work goes in portions, one in each turn, with one batch on its way at a time: the
  # comparing too, and the writing of the record, which only grows by what has changed.
  #
  # `index` is the system's search, or nil where the app can't have any. It answers these, and
  # calls each block on the main thread:
  #
  # - `later` calls its block in a later turn.
  # - `token` gives its block what the last batch left there, or nil when the search has lost all
  #   of it, and whether it could be asked.
  # - `change(add, gone, token)` puts in [identifier, domain, SearchEntries::Entry] each, takes out
  #   the identifiers of `gone`, and keeps the token. Its block gets whether that was done.
  # - `drop(domains)` takes out all of each bakery, and `clear(domains)` all that is this app's,
  #   which are those of the bakeries. Each tells its block whether that was done.
  # - `own` gives the identifier of a result as it was put there, or an empty one for a result that is
  #   somebody else's.
  # - `read(activity)` gives what somebody did there, from what the system handed the app: [:show, identifier] for a
  #   result that they chose, [:search, words] when they go on with their search in the app, or nil for something else.
  # - `when_lost` has its block get identifiers that the search wants again, or nil for all, and
  #   what to call once that is noted.
  #
  # `record` keeps what the app has put there, as a list of steps that JSON can have, each an Array.
  # `read` gives it as lines, each with the JSON of some steps, so that years of them are read a line
  # in a turn. `append(steps, durable:)` adds some, which with `durable` outlast a
  # loss of power too, and `rewrite(steps)` puts others in the place of all. The last two give
  # whether that was done. It has to outlast each bakery's folder,
  # since it is what says which bakeries are in the search.
  #
  # `words` presents a result, as SearchEntries has it. `help` is a HelpEntries, whose pages are there
  # whichever bakery is open, or nil.
  class KeepSearch
    # The domain of the results of the help, which no bakery has.
    HELP = "help"
    # How many things are looked at in one turn. A drawing takes some milliseconds.
    PORTION = 10
    # How many are compared in one turn with what the record has, in some 10 ms.
    COMPARED = 300
    # After so many batches, the record is written, so that an app that ends sends little again.
    SAVED = 100

    def initialize(index = nil, record = nil, words = nil, help: nil)
      @presents = words
      @index = index
      @record = record
      @help = SearchPart.new(HELP, help) if help&.there?
      @off = false
      @bakeries = {}
      @steps = [] #: Array[Array[untyped]]
      # Until the app has said which bakeries it has, none counts as gone.
      @domains = nil #: Array[String]?
      @batches = 0
      # Whether the steps that are yet to be written name what the record has never had.
      @owed = false
      @unread = index ? record&.read.to_a : [] #: Array[String]
      @steps_read = 0
      @waiting = [] #: Array[^() -> void]
      index&.when_lost { |identifiers, done| lost(identifiers, done) }
    end

    # Whether the app can have anything found at all.
    def possible? = !@index.nil?
    def on?
      read_the_rest
      !@off
    end

    def on=(wanted)
      return unless possible?

      read_the_rest
      note("off", !wanted)
      save
      parts.each(&:look_at_all)
      settle
    end

    # The Records of the bakery that is open from now on, or nil for none, by the `domain` that its results have,
    # and the domains of all that the device has.
    def about(records, domain:, domains:)
      words = @presents
      @open = records && words && watched(records, domain.to_s, words)
      @domains = domains
      # A screen that asked before is gone with its bakery.
      @chosen = @missing = @searched = nil
      settle
    end

    # Somebody chose a result, by its identifier, which can have started the app. The block of
    # `when_chosen` gets the kind and the id of what to show, once there is a bakery and a screen.
    # Where the bakery that is open doesn't have it, the block of `when_missing` hears of that, so
    # set it before that of `when_chosen`.
    def choose(identifier)
      @wanted = (@index ? @index.own(identifier) : identifier).split("/", 3)
      show_wanted
    end

    # Does what somebody did with the search, from an activity as the system handed it to the app, and returns whether it was one of the
    # search's.
    def take_up(activity)
      what, said = @index&.read(activity)
      what == :show ? choose(said.to_s) : said && look_for(said)
      !what.nil?
    end

    # Somebody goes on with their search in the app. The block of `when_searched` gets the words.
    def look_for(text)
      @words = text
      search_wanted
    end

    # The block gets the path of a page of the help that somebody chose. It needs no bakery, so it stays
    # whichever is open, until there is another block, or none.
    def when_help_chosen(&block)
      @helping = block
      show_wanted
    end

    def when_missing(&block) = @missing = block

    def when_chosen(&block)
      @chosen = block
      show_wanted
    end

    def when_searched(&block)
      @searched = block
      search_wanted
    end

    # Does what there is to do, a portion in each turn, and then calls the block. Say so when
    # somebody comes back to the app, since the search can have refused something before.
    def settle(&done)
      return @waiting << done if done && @busy
      return done&.call if !possible? || @busy

      @waiting << done if done
      @busy = true
      @index.later { step }
    end

    private

    # What there is to keep in step. The help has few pages, and years of orders can take a while.
    def parts = [@help, @open].compact

    def show_wanted
      domain, kind, id = @wanted
      return show_page(id.to_s) if domain == HELP
      return unless domain && (open = @open) && (chosen = @chosen)

      @wanted = nil
      return chosen.call(kind.to_s, id.to_s) if domain == open.domain && open.entries.of(kind.to_s, id.to_s)

      @missing&.call
    end

    def show_page(path)
      helping = @helping or return
      @wanted = nil
      helping.call(path)
    end

    def search_wanted
      return unless (words = @words) && (searched = @searched)

      @words = nil
      searched.call(words)
    end

    # A bakery as a part of the search, which hears of each change for as long as that is the one that is
    # open.
    def watched(records, domain, words)
      entries = SearchEntries.new(words, orders: records.orders, customers: records.customers, showpieces: records.showpieces, clock: records.clock)
      part = SearchPart.new(domain, entries)
      records.bell.watch_things do |things|
        next unless @open.equal?(part)

        things ? part.look_at(entries.touched(things)) : part.look_at_all
        settle
      end
      part
    end

    # Each step of the record, as it is taken here and as it is read again.
    def take(step)
      what, first, key, digest = step
      case what
      when "off" then @off = first
      when "token"
        @token = first
        @bakeries = {}
      when "put" then (@bakeries[first] ||= {})[key] = digest
      when "delete" then @bakeries[first]&.delete(key)
      when "drop" then @bakeries.delete(first)
      end
    end

    def note(*step)
      take(step)
      @steps << step
      @owed = true if step.first == "put" && step.last.nil?
    end

    # Returns whether all that was noted is in the record now.
    def save
      @batches = 0
      return true if @steps.empty?
      # A wait for the drive is for what has to be there before the search has it.
      return false unless @record&.append(@steps, durable: @owed)

      @owed = false
      @steps = []
      true
    end

    def read_the_rest
      read_a_line until @unread.empty?
    end

    # A record that can't be read says nothing, so all of the search is made anew. One that has
    # mostly what no longer holds is written anew.
    def read_a_line
      line = @unread.shift or return
      steps = JSON.parse(line)
      steps.each { |step| take(step) }
      @steps_read += steps.size
      @record&.rewrite(all_steps) if @unread.empty? && @steps_read > (3 * @bakeries.sum { |_, keys| keys.size }) + COMPARED
    rescue JSON::ParserError
      @unread = []
      take(["token", nil])
      @record&.rewrite([])
    end

    def all_steps
      puts = @bakeries.flat_map { |domain, keys| keys.map { |key, digest| ["put", domain, key, digest] } }
      [["off", @off], ["token", @token], *puts]
    end

    def step
      unless @unread.empty?
        read_a_line
        return go_on
      end
      return finish unless @domains
      return empty unless on?
      return ask unless @asked
      return drop unless gone_bakeries.empty?

      part = parts.find { |one| !one.settled? } or return finish
      return begin_to_compare(part) if part.all?
      return compare(part) if part.comparing?

      send_portion(part)
    end

    # Takes all of it out, and the record with it, but for the switch.
    def empty
      return finish if !@token && @bakeries.empty?

      @index.clear(all_domains) do |done|
        next finish unless done

        note("token", nil)
        @asked = false
        save
        step
      end
    end

    # Whether the search still has what the record says. A device can throw it all away.
    def ask
      @index.token do |token, answered|
        next finish unless answered

        @asked = true
        token && token == @token ? step : begin_anew
      end
    end

    def begin_anew
      @index.clear(all_domains) do |done|
        unless done
          @asked = false
          next finish
        end

        note("token", SecureRandom.alphanumeric(12))
        parts.each(&:look_at_all)
        next finish unless save

        step
      end
    end

    def gone_bakeries = @bakeries.keys - there
    def all_domains = @bakeries.keys | there
    # The domains of all that the device has.
    def there = @domains.to_a + (@help ? [HELP] : [])

    def drop
      gone = gone_bakeries
      @index.drop(gone) do |done|
        next finish unless done

        gone.each { |domain| note("drop", domain) }
        save
        step
      end
    end

    def begin_to_compare(part)
      part.begin_to_compare(@bakeries[part.domain]&.keys)
      go_on
    end

    # All that may go there is written down first, so that nothing is there that the record doesn't
    # know of.
    def compare(part)
      held = @bakeries[part.domain] ||= {}
      keys = part.next_to_compare(COMPARED).select { |key| held.key?(key) || part.entered?(key) }
      keys.each { |key| note("put", part.domain, key, nil) unless held.key?(key) }
      part.look_at(keys)
      return finish unless save

      go_on
    end

    def send_portion(part)
      held = @bakeries[part.domain] ||= {}
      add, gone = portion(part, held)
      return go_on if add.empty? && gone.empty?

      add.each { |key, _, _| note("put", part.domain, key, nil) unless held.key?(key) }
      return finish if @owed && !save

      send_batch(part, add, gone)
    end

    # What of the next few has to go there, each with its digest, and what has to go from there.
    def portion(part, held)
      add = [] #: Array[[String, SearchEntries::Entry, String]]
      gone = [] #: Array[String]
      part.next_to_look_at(PORTION).each do |key|
        entry = part.entry(key)
        next (gone << key if held.key?(key)) unless entry

        digest = digest(entry)
        add << [key, entry, digest] unless held[key] == digest
      end
      [add, gone]
    end

    def send_batch(part, add, gone)
      domain = part.domain
      items = add.map { |key, entry, _| ["#{domain}/#{key}", domain, entry] }
      @index.change(items, gone.map { |key| "#{domain}/#{key}" }, @token.to_s) do |done|
        unless done
          part.look_at([*add.map(&:first), *gone])
          next finish
        end

        add.each { |key, _, digest| note("put", domain, key, digest) }
        gone.each { |key| note("delete", domain, key) }
        @batches += 1
        save if !gone.empty? || @batches >= SAVED
        go_on
      end
    end

    # What a result shows and is found by. Of a cake, only what its drawing has.
    def digest(entry)
      cake = entry.cake
      drawn = cake && [cake.tier_inches, cake.shape, cake.icing.to_h, cake.piping, cake.font, cake.pieces.map { |piece| [piece.words, piece.tint.to_h, piece.size, piece.bold, piece.italic, piece.underline] }]
      Digest::SHA256.hexdigest(JSON.generate([entry.title, entry.text, entry.words, entry.rank, drawn]))[0, 16].to_s
    end

    def lost(identifiers, done)
      read_the_rest
      if identifiers
        identifiers.each do |identifier|
          domain, key = identifier.split("/", 2).map(&:to_s)
          note("put", domain.to_s, key.to_s, nil) if @bakeries[domain]&.key?(key.to_s)
          parts.find { |part| part.domain == domain }&.look_at([key.to_s])
        end
      else
        note("token", nil)
        @asked = false
      end
      save
      done.call
      settle
    end

    def go_on = @index.later { step }

    def finish
      save
      @busy = false
      @waiting.shift(@waiting.size).each(&:call)
    end
  end
end
