# frozen_string_literal: true

require_relative "looking"

# Fills in a form as a screen does: it tells the controller, and looks at the view model each time that it reads that. So `form.tiers = 2`
# tells the controller of two tiers, and `form.tiers` looks first. A part of the form, such as its `allergies`, is one of these too. `form.photo` says whether there is one, and `form.part(:photo)` has its bytes.
class FilledIn
  # What House gives for a form: the controller, the view model, and its parts, if it has any.
  def initialize(filling)
    @controller, @shown, @parts = filling
  end

  # Of what somebody asks while they type: some letters, the cake with a message, and what a text says of the sizes.
  def pieces(from, size) = asked(:letters) { |controller| controller.look_at_letters(from, size) }
  def look_saying(message) = asked(:saying) { |controller| controller.look_saying(message) }
  def sizes?(text) = asked(:sizes_fit) { |controller| controller.check_sizes(text) }

  # Writes it down, and gives its id where there is one.
  def write_down
    @controller.write_down
    @shown.written if @shown.respond_to?(:written)
  end

  # Adds a line or a package, and gives why it is no good, or nil.
  def add_line(**line) = asked(:refusal) { |controller| controller.add(line) }
  def put_package(**package) = asked(:refusal) { |controller| controller.put_package(package) }

  # Takes a person of the contacts, and gives the controller and the view model of what there is to ask.
  def take_contact(name, numbers) = @parts.fetch(:contact).tap { |controller, _question| controller.take(name, numbers) }

  # What there is to see of a part, such as the photo.
  def part(name) = Looking.at(@parts.fetch(name))
  def respond_to_missing?(name, private = false) = @shown.respond_to?(name) || @controller.respond_to?(name) || super

  def method_missing(name, *, **, &)
    return @controller.public_send(name.to_s.chomp("="), *, **, &) if name.end_with?("=")
    return FilledIn.new(@parts.fetch(name)) if @parts&.key?(name) && name != :photo

    given = [*, *{ ** }]
    given.empty? && !block_given? && @shown.respond_to?(name) ? asked(name) { nil } : @controller.public_send(name, *, **, &)
  end

  private

  # What the view model has once the controller has told of something.
  def asked(name)
    @controller.look if @controller.respond_to?(:look)
    yield @controller
    @shown.public_send(name)
  end
end
