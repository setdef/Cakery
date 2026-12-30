# frozen_string_literal: true

require "securerandom"
require_relative "../bakery/opening/boundary"

# Takes some time and memory, and a Ruby can lack it, so it is loaded once somebody locks something.
autoload(:OpenSSL, "openssl")

module Bakery
  # Locks bytes with a password, in the form of https://c2sp.org/age, which the program `age` and
  # others open. OpenSSL has every cipher, and what is here only puts them together as that page says.
  module Age
    # It isn't in this form, or its first lines aren't as anybody writes them.
    class NotAge < CannotOpen
      def initialize(reason = :damaged_file) = super
    end

    # It was locked with a key, so no password opens it.
    class NoPassword < CannotOpen
      def initialize = super(:locked_with_key)
    end

    # The password was right, and the rest isn't as it was locked.
    class Broken < CannotOpen
      def initialize = super(:damaged_file)
    end

    # Each guess of a password takes 2**FACTOR KB of memory at once: 256 MB, and half a second on a
    # Mac. `age` itself has whoever guesses pay as much.
    FACTOR = 18
    # Whoever opens a file goes by the factor in it, and anybody can write one. This is 512 MB. One
    # iPhone can do 20, and iOS ends the app at 21 there (iOS 27.2.1), but others have less memory.
    MOST = 19
    LABEL = "age-encryption.org/v1/scrypt".b
    KEY = 16
    SALT = 16

    # The ciphers, as OpenSSL has them.
    module Ciphers
      NAME = "chacha20-poly1305"
      NONCE = ("\0" * 12).b
      TAG = 16

      module_function

      def possible?
        OpenSSL::KDF.respond_to?(:scrypt) && OpenSSL::Cipher.ciphers.include?(NAME)
      rescue LoadError
        false
      end

      def seal(key, bytes, nonce = NONCE)
        cipher = OpenSSL::Cipher.new(NAME).encrypt
        cipher.key = key
        cipher.iv = nonce
        # OpenSSL refuses to be given nothing.
        "#{cipher.update(bytes) unless bytes.empty?}#{cipher.final}#{cipher.auth_tag(TAG)}".b
      end

      # What was sealed, or nil when that isn't as it was, or was sealed with something else.
      def unseal(key, sealed, nonce = NONCE)
        size = sealed.bytesize - TAG
        return if size.negative?

        cipher = OpenSSL::Cipher.new(NAME).decrypt
        cipher.key = key
        cipher.iv = nonce
        cipher.auth_tag = sealed.byteslice(size, TAG).to_s
        "#{cipher.update(sealed.byteslice(0, size).to_s) unless size.zero?}#{cipher.final}".b
      rescue OpenSSL::Cipher::CipherError
        nil
      end

      # Another key, from one and what it is for.
      def derive(key, info, salt: "") = OpenSSL::KDF.hkdf(key, salt:, info:, length: 32, hash: "SHA256")

      # The key that a password comes to. `wait` is called again and again until it is there, since
      # OpenSSL lets the other threads go on.
      def stretch(password, salt, factor, wait)
        work = Thread.new { OpenSSL::KDF.scrypt(password, salt: LABEL + salt, N: 1 << factor, r: 8, p: 1, length: 32) }
        work.report_on_exception = false
        wait.call until work.join(0) if wait
        work.value
      end
    end

    class << self
      # Whether this Ruby has what it takes.
      def possible? = Ciphers.possible?

      # Whether a file begins as one in this form does.
      def age?(io) = io.read(Header::FIRST.bytesize) == Header::FIRST

      # Locks what the block writes to the Writer that it gets.
      def lock(io, password, factor: FACTOR, wait: nil)
        key = SecureRandom.bytes(KEY)
        salt = SecureRandom.bytes(SALT)
        Header.for_password(key, salt, factor, Ciphers.stretch(password, salt, factor, wait)).write(io)
        writer = Writer.new(io, key)
        yield writer
        writer.close
      end

      # A Reader of what was locked. That raises a Broken where something isn't as it was, which can
      # be at the very end, so nothing of it counts before all was read.
      def open(io, password, wait: nil)
        header = Header.read(io)
        salt, factor, sealed = header.password
        raise NotAge, :too_much_memory if factor > MOST

        key = Ciphers.unseal(Ciphers.stretch(password, salt, factor, wait), sealed) or raise WrongPassword
        header.check(key)
        Reader.new(io, key)
      end
    end
  end
end

require_relative "age/header"
require_relative "age/payload"
