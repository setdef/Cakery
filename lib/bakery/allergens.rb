# frozen_string_literal: true

require "set"

module Bakery
  # What somebody can be allergic to, in whatever words they have for it. The app begins
  # with the nine that US law calls major, and staff add others by writing them down.
  #
  # Two words match when they can mean the same thing. "Nuts" can be tree nuts or peanuts,
  # so it matches both, and a doubt never hides a warning.
  module Allergens
    MAJOR = ["Milk", "Eggs", "Fish", "Shellfish", "Tree Nuts", "Peanuts", "Wheat", "Soybeans", "Sesame"].freeze

    # Other words for each of them.
    SYNONYMS = {
      "Milk" => ["dairy", "cow's milk", "cows milk", "milk product"], "Eggs" => ["hen's egg"], "Fish" => ["finfish"], "Shellfish" => ["crustacean", "crustacean shellfish"], "Tree Nuts" => ["treenut"],
      "Peanuts" => ["groundnut"], "Wheat" => ["wheat flour"], "Soybeans" => %w[soy soya soybean], "Sesame" => ["sesame seed"]
    }.freeze

    # What is one of them, or has one in it. Whoever wrote such a word meant less than all
    # of that kind, so it stays as it is, and matches the kind.
    KINDS = {
      "Milk" => %w[lactose casein whey butter cream cheese yogurt buttermilk], "Eggs" => ["egg white", "egg yolk", "albumin"], "Fish" => %w[salmon tuna cod anchovy], "Shellfish" => %w[shrimp prawn crab lobster crayfish],
      "Tree Nuts" => ["nut", "almond", "walnut", "pecan", "cashew", "hazelnut", "filbert", "pistachio", "macadamia", "macadamia nut", "brazil nut", "pine nut", "chestnut", "marzipan"], "Peanuts" => ["nut", "peanut butter"],
      "Wheat" => %w[gluten spelt semolina farina durum], "Soybeans" => ["tofu", "soy lecithin"], "Sesame" => %w[tahini]
    }.freeze

    # A word without what makes no difference to its meaning.
    def self.plain(word) = word.to_s.downcase.tr("’-", "' ").squeeze(" ").strip.sub(/ (allergy|allergies)\z/, "").then { |text| text.end_with?("ies") ? "#{text[..-4]}y" : text.sub(/(?<=[^s])s\z/, "") }

    MEANS = MAJOR.each_with_object(Hash.new { |_, word| [word] }) do |name, means|
      [name, *SYNONYMS.fetch(name), *KINDS.fetch(name)].each { |word| means[plain(word)] = [*means.fetch(plain(word), []), name] }
    end.freeze
    NAMES = MAJOR.to_h { |name| [name, [name, *SYNONYMS.fetch(name)].map { |word| plain(word) }] }.freeze
    private_constant :MEANS, :NAMES

    # Whether two words can mean the same thing.
    def self.match?(one, other) = MEANS[plain(one)].intersect?(MEANS[plain(other)])

    # Whether everybody who says what an ingredient has in it says so of this.
    def self.major?(word) = MEANS[plain(word)].intersect?(MAJOR)

    # The words in a text, as "milk, soy and kiwi". Each has the name that `known` has for
    # it, whatever its case and its number.
    def self.read(text, known = MAJOR) = text.split(/[,;\n]|\band\b|&/).map(&:strip).reject(&:empty?).map { |word| name(word, known) }.uniq

    # The name that something goes by here.
    def self.name(word, known = MAJOR)
      NAMES.find { |_, words| words.include?(plain(word)) }&.first || known.find { |one| plain(one) == plain(word) } || word.sub(/\A\p{Ll}/, &:upcase)
    end

    # What an ingredient contains, once somebody says that: names, or nothing where they say so.
    # Until then it is nil.
    def self.said(names, nothing:) = names.any? || nothing ? names : nil

    # Names in the order in which every list has them: the major ones first.
    def self.in_order(names) = names.uniq.sort_by { |name| [MAJOR.index(name) || MAJOR.size, name] }
  end
end
