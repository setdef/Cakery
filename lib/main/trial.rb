# frozen_string_literal: true

module Bakery
  # A second bakery, for whoever tries the app on a device that has a bakery of theirs. The
  # app is started with a word in CAKERY_TRIAL, and then keeps, remembers, and shares under
  # other names, all with that word. Devices that are started with one word share one bakery.
  #
  # Whoever puts an app together makes one, and hands it to whatever has a name on the device.
  class Trial
    # An empty word is for the bakery that somebody works with.
    def initialize(word = "")
      raise ArgumentError, "CAKERY_TRIAL can have only letters and digits, and has #{word.inspect}" unless word.match?(/\A[A-Za-z0-9]*\z/)

      @word = word
    end

    # The name for something of the bakery's: the plain one, or the trial's.
    def name(plain) = @word.empty? ? plain : "#{plain}.#{@word}"
    # What a trial puts before each of many names that it has in one place with others.
    def mark = @word.empty? ? "" : "#{@word}-"
  end
end
