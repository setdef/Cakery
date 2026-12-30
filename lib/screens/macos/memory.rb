# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Remembers how somebody left the office: its settings, windows, columns, and toolbars.
    #
    # The settings have a file of their own. AppKit writes the rest into the file of the
    # program, which without an app around it is Ruby's, shared with every other Ruby
    # program. So each name there says whose it is.
    class Memory
      NAME = "com.setdef.step.example.bakery.desktop"

      # An app has the file under its own identifier as the one of the program, which macOS opens
      # only without a name. `clone` is the name of that of a clone's program, and `trial` gives the names here.
      def initialize(trial, clone = "ruby")
        @name = trial.name(NAME)
        app = @name == Step::NSBundle.main_bundle.bundle_identifier
        @settings = Step::NSUserDefaults.alloc.init_with_suite_name((@name unless app))
        take_along(clone) if app && self["NSWindow Frame #{@name} office"].nil?
      end

      def [](setting) = @settings.object_for_key(setting)

      def []=(setting, value)
        @settings.set_object(value, for_key: setting)
      end

      # Puts a window where it was, or where the block does, or in the middle of the screen.
      def window(window, part)
        block_given? ? yield : window.center unless window.set_frame_using_name("#{@name} #{part}")
        window.frame_autosave_name = "#{@name} #{part}"
      end

      def split(split, part) = split.autosave_name = "#{@name} #{part}"

      def table(table, part)
        table.autosave_name = "#{@name} #{part}"
        table.autosave_table_columns = true
      end

      def toolbar(part) = Step::NSToolbar.alloc.init_with_identifier("#{@name} #{part}").tap { |bar| bar.autosaves_configuration = true }

      private

      # Whoever had the office open from a clone finds its windows and columns as they left them.
      def take_along(clone)
        @settings.persistent_domain_for_name(clone).to_h.each { |name, value| self[name] = value if name.include?("#{@name} ") }
      end
    end

    # Remembers nothing beyond the program's end, for the tests.
    class Forgetful
      def initialize = @settings = {}
      def [](setting) = @settings[setting]

      def []=(setting, value)
        @settings[setting] = value
      end

      def window(window, _part) = block_given? ? yield : window.center
      def split(_split, _part) = nil
      def table(_table, _part) = nil
      def toolbar(part) = Step::NSToolbar.alloc.init_with_identifier(part)
    end
  end
end
