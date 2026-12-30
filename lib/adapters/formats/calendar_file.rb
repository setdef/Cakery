# frozen_string_literal: true

module Bakery
  # A file that a calendar app opens, with one event, as RFC 5545 has it. The event's times have no
  # zone, so it is at that time on the clock wherever somebody looks, as the pickup is.
  module CalendarFile
    # In bytes, without the end of a line.
    LINE = 75
    AT = "%Y%m%dT%H%M%S"

    def self.of(title:, starts:, ends:, url:, uid:, made: Time.now)
      lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//setdef//Cakery//EN", "BEGIN:VEVENT", "UID:#{uid}", "DTSTAMP:#{made.getutc.strftime(AT)}Z",
               "DTSTART:#{starts.strftime(AT)}", "DTEND:#{ends.strftime(AT)}", "SUMMARY:#{text(title)}", "URL:#{url}", "END:VEVENT", "END:VCALENDAR"]
      lines.map { |line| "#{folded(line)}\r\n" }.join
    end

    def self.text(words) = words.gsub(/[\\;,]/) { |mark| "\\#{mark}" }.gsub(/\R/, "\\n")

    # A longer line goes on in the next, which begins with a space, and no character is cut in two.
    def self.folded(line)
      line.each_char.with_object([+""]) do |char, parts|
        parts << +" " if parts.last.bytesize + char.bytesize > LINE
        parts.last << char
      end.join("\r\n")
    end
    private_class_method :text, :folded
  end
end
