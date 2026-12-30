# frozen_string_literal: true

module Bakery
  module Age
    # Bytes as a header has them: in base64 without padding, for which there is one way to write each.
    module Text
      def self.encode(bytes) = [bytes].pack("m0").delete("=")

      # The bytes, or nil for a text that isn't written so.
      def self.decode(text)
        bytes = text.ljust((text.size + 3) / 4 * 4, "=").unpack1("m0").to_s
        bytes if encode(bytes) == text
      rescue ArgumentError
        nil
      end
    end

    # What gives the key of a file to somebody: arguments, of which the first says in which way, and
    # bytes.
    Stanza = Data.define(:arguments, :body)

    class Stanza
      LINE = 64

      # Reads one from its lines, without their ends.
      def self.parse(lines)
        arrow, *arguments = lines.first.to_s.split(/ /, -1)
        *full, last = lines.drop(1)
        body = Text.decode([*full, last].join) if last && last.size < LINE && full.all? { |line| line.size == LINE }
        raise NotAge unless body && arrow == "->" && arguments.any? && arguments.all?(/\A[!-~]+\z/)

        new(arguments, body)
      end

      # The last line isn't full, so there is an empty one after a body that fills its lines.
      def to_s
        text = Text.encode(body)
        ["-> #{arguments.join(' ')}", *(0..(text.size / LINE)).map { |at| text[at * LINE, LINE] }].map { |line| "#{line}\n" }.join
      end
    end

    # The first lines of a file, which say how somebody gets its key. `mac` proves that these are as
    # whoever locked the file wrote them.
    Header = Data.define(:stanzas, :mac)

    class Header
      FIRST = "age-encryption.org/v1\n".b
      LAST = "---"
      # More than anybody writes, in bytes and in lines, so that no file fills the memory.
      LONGEST = 4096
      LINES = 1000

      def self.for_password(key, salt, factor, password_key)
        header = new([Stanza.new(["scrypt", Text.encode(salt), factor.to_s], Ciphers.seal(password_key, key))], "")
        header.with(mac: header.sum(key))
      end

      # Reads the lines, and leaves what comes after them.
      def self.read(io)
        raise NotAge, :not_locked unless Age.age?(io)

        lines = [] #: Array[String]
        until (line = line(io)).start_with?(LAST)
          lines << line
          raise NotAge if lines.size > LINES
        end
        mac = Text.decode(line[/\A#{LAST} (\S{43})\z/o, 1].to_s).to_s
        raise NotAge if mac.empty? || lines.empty?

        new(lines.slice_before(/\A->/).map { |part| Stanza.parse(part) }, mac)
      end

      # A line without its end. `chomp` would take a carriage return too, which no line may have.
      def self.line(io)
        line = io.gets("\n", LONGEST)
        line&.end_with?("\n") ? line.byteslice(0...-1).to_s : raise(NotAge)
      end
      private_class_method :line

      # What a password gets the key by: a salt, the factor, and the key as it was sealed.
      def password
        stanza = stanzas.find { |one| one.arguments.first == "scrypt" } or raise NoPassword
        _way, salt, factor, *more = stanza.arguments
        salt = Text.decode(salt.to_s).to_s
        raise NotAge unless stanzas.one? && more.empty? && salt.bytesize == SALT && factor.to_s.match?(/\A[1-9][0-9]*\z/) && stanza.body.bytesize == KEY + Ciphers::TAG

        [salt, factor.to_i, stanza.body]
      end

      def check(key) = OpenSSL.secure_compare(sum(key), mac) || raise(Broken)
      def sum(key) = OpenSSL::HMAC.digest("SHA256", Ciphers.derive(key, "header"), text)
      def write(io) = io.write("#{text} #{Text.encode(mac)}\n")

      private

      def text = "#{FIRST}#{stanzas.join}#{LAST}"
    end
  end
end
