# frozen_string_literal: true

module Bakery
  # Times and amounts as the bakery writes them.
  module Words
    # Cents show only where there are some.
    def self.money(cents)
      dollars, rest = cents.abs.divmod(100)
      "#{'-' if cents.negative?}$#{dollars.digits.each_slice(3).map(&:join).join(',').reverse}#{format('.%02d', rest) unless rest.zero?}"
    end

    # An amount of an ingredient, such as "12.5 lb".
    def self.amount(number, unit) = "#{number.round(2).to_s.delete_suffix('.0')} #{unit}".strip
    # What a recipe takes of one, an Output::Takes.
    def self.takes(takes) = "#{amount(takes.amount, takes.unit)} #{takes.name}"

    # An amount in dollars, as somebody enters it, in cents.
    def self.cents(dollars) = (dollars * 100).round

    # What an order costs, and what is owed for it.
    def self.payment(order)
      owed = order.owed
      state = if owed.negative? then "#{money(-owed)} to give back"
              elsif owed.zero? then "paid"
              else order.received.zero? ? "not paid" : "#{money(owed)} owed"
              end
      "#{money(order.price)}, #{state}"
    end

    # Texts in a line, without those that say nothing.
    def self.join(*texts) = texts.reject(&:empty?).join(", ")

    # Several names in a sentence, such as "milk, eggs, and wheat".
    def self.list(names, word = "and") = names.size < 3 ? names.join(" #{word} ") : "#{names.first(names.size - 1).join(', ')}, #{word} #{names.last}"

    # As many of some lines as somebody reads, and how many more there are.
    def self.some(lines, most = 12) = lines.size > most ? [*lines.first(most), "And #{lines.size - most} more"] : lines

    # What to call somebody who works here. The one who reads it is "you".
    def self.person(person)
      return "you" if person.here
      return person.name unless person.name.empty?

      person.owner ? "the owner" : "somebody else"
    end

    # What it takes to find the cake of an order, and no more: it can show where others read it, so
    # it has nothing of the customer, not even their name, and nothing of money.
    def self.to_find(found) = "#{size(found).sub(/\A\p{Ll}/, &:upcase)}, #{list(found.flavors)}. Order #{found.label}."

    # What there is something to say of, from texts or lists by their captions.
    def self.filled(parts) = parts.reject { |_, said| said.empty? }

    # With `this_year`, a day of another one has its year, so that no two days are called the same.
    def self.day(time, this_year: time.year) = time.strftime(time.year == this_year ? "%a, %b %-d" : "%a, %b %-d, %Y")
    def self.time(time) = time.strftime("%-I:%M %p")
    def self.pickup(time) = "#{day(time)} at #{time(time)}"
    # How large a cake is, of an Output::Cake or of what else has these parts, with the sizes of its tiers when they aren't the usual ones.
    def self.size(cake) = "#{tiers(cake.tiers)}, #{cake.shape.downcase}#{", #{cake.odd_sizes} inches" unless cake.odd_sizes.empty?}"

    # What a cake looks like, for somebody who can't see it.
    def self.cake(cake)
      message = cake.message.empty? ? "" : ", that says #{cake.message}"
      "A #{cake.shape.downcase} cake with #{tiers(cake.tiers)} of #{cake.flavors.join(' and ')}#{message}"
    end

    # How elaborate the piping is, of the `most` that there is. Nobody knows here how much there is of what a later version of the app has.
    def self.piping(level, most) = level.zero? ? "None" : "#{level}#{" of #{most}" if level <= most}"

    # What an order says of allergies. Silence could mean that nobody asked.
    def self.allergies(names, asked) = names.any? ? list(names) : (asked ? "None" : "Nobody has asked")

    # What somebody can be allergic to in a flavor or a cake, and what nobody has said.
    def self.contents(contains, unsaid) = [contains.join(", "), (unsaid.empty? ? "" : "not known for #{list(unsaid)}")].reject(&:empty?).join("; ")

    def self.orders(count) = count == 1 ? "1 order" : "#{count} orders"
    def self.tiers(count) = count == 1 ? "1 tier" : "#{count} tiers"
  end
end
