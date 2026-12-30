# frozen_string_literal: true

# Has a Ruby print where each of its threads is when Watch is about to end it.
# Linux has no such signal, and there Watch doesn't send it.
if Signal.list.key?("INFO")
  trap("INFO") do
    places = Thread.list.map { |thread| "#{thread.inspect}\n#{Array(thread.backtrace).map { |line| "  #{line}\n" }.join}" }
    # A test can have put something else in $stderr.
    STDERR.syswrite(places.join)
  end
end
