# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "fileutils"
require "tmpdir"
require_relative "../apple/named"
require_relative "field"

module Bakery
  module IOS
    # A copy of everything that the bakery keeps, which goes where somebody chooses in the
    # iPhone's files, and comes back from there. One can take long to make, and whoever chose it goes on
    # anywhere in the app meanwhile.
    class Copies < C::NSObject
      adopt :UIDocumentPickerDelegate

      # In seconds, between two turns of the work, and between two looks whether a screen is free.
      BETWEEN = 0.01
      AGAIN = 0.5
      # How many steps a bar has from its beginning to its end.
      STEPS = 1000

      # Does a copy on its way, given as its controller and its view model, a little in each turn of the app, so that whoever is at work has theirs.
      # The block is called after each, with whether there is more to do. Gives the NSTimer, for
      # whoever stops it. One of this kind waits while somebody scrolls.
      def self.turns(copy)
        C::NSTimer.scheduled_timer_with_time_interval(BETWEEN, repeats: true) do |timer|
          controller, shown = copy
          controller.go_on
          timer.invalidate unless shown.more
          yield shown.more
        end
      end

      # How far the copy is that is being made, as an NSProgress, or nil, and what that is called. And
      # whether there is a locked one that has yet to go somewhere.
      attr_reader :progress

      def title = @copy&.last&.title
      def ready? = !@ready.nil?

      # `front` gives the screen that nothing covers, or nil while the app has none. The block is
      # called when a copy begins, is ready, or is gone.
      def initialize(front, &changed)
        super()
        @front = front
        @changed = changed
        # The app can have ended before it deleted the last ones.
        [false, true].each { |locked| forget(place(locked)) }
      end

      # Makes a copy under a name. The block gets the path that it is to have, and gives the copy on its way, a
      # controller and its view model.
      # `locked` is whether a password locks it.
      def make(name, locked: false)
        # What is there is from before, and nobody chose a place for it.
        forget(place(locked))
        FileUtils.mkdir_p(place(locked))
        path = File.join(place(locked), name)
        copy = @copy = yield(path)
        controller, shown = copy
        controller.begin
        return ended(shown, path, locked) unless shown.more

        @progress = C::NSProgress.discrete_progress_with_total_unit_count(STEPS)
        @turns = Copies.turns(copy) do |more|
          @progress&.completed_unit_count = (shown.done * STEPS).floor
          ended(shown, path, locked) unless more
        end
        @changed.call
      end

      def stop
        @turns&.invalidate
        @copy&.first&.stop
        let_go_of_work
      end

      # Has somebody choose where the copy at a path goes, which is otherwise the locked one that is ready.
      def save(path = @ready)
        return unless path

        @chosen = nil
        @leaving = path
        show(C::UIDocumentPickerViewController.alloc.init_for_exporting_ur_ls([C::NSURL.file_url_with_path(path)], as_copy: true), @front.call)
      end

      # Has somebody choose a copy: a folder, or with `locked`, a file too. The block gets its NSURL,
      # which the app may read once it has asked for that.
      def choose(screen, locked: false, &chosen)
        @chosen = chosen
        kinds = [C::UTTypeFolder, *(C::UTTypeData if locked)]
        show(C::UIDocumentPickerViewController.alloc.init_for_opening_content_types(kinds), screen)
      end

      def document_picker(_files, did_pick_documents_at_ur_ls:)
        return @chosen.call(did_pick_documents_at_ur_ls.first_object) if @chosen

        # iOS has its own by now.
        forget(File.dirname(@leaving))
        @changed.call
      end

      # A locked copy waits for another time. Nobody can read it meanwhile, as they could another one.
      def document_picker_was_cancelled(_files)
        forget(File.dirname(@leaving)) unless @chosen || @leaving == @ready
      end

      private

      def ended(copy, path, locked)
        trouble = copy.trouble
        @ready = path if locked && !trouble
        let_go_of_work
        when_free { trouble ? Kit.tell(@front.call, trouble.title, trouble.text) : save(path) }
      end

      def let_go_of_work
        @copy = @turns = @progress = nil
        @changed.call
      end

      # Calls the block once a screen can show something. While an alert is there, or another screen
      # comes or goes, UIKit doesn't show a further one.
      def when_free(&)
        front = @front.call
        busy = front.nil? || front.is_a?(C::UIAlertController) || front.is_a?(C::UIDocumentPickerViewController) || front.being_presented? || front.being_dismissed?
        busy ? C::NSTimer.scheduled_timer_with_time_interval(AGAIN, repeats: false) { |_timer| when_free(&) } : yield
      end

      def show(files, screen)
        files.delegate = self
        screen.present_view_controller(files, animated: true, completion: nil)
      end

      def place(locked) = File.join(Dir.tmpdir, locked ? "Locked Copy" : "Copy")

      # Deletes the copy in a folder here.
      def forget(folder)
        @ready = nil if folder == place(true)
        FileUtils.rm_rf(folder)
      end
    end

    # The row of the settings for a copy that is being made: how far it is, and a button to stop it.
    # It answers what a Field does.
    class CopyRow
      attr_reader :cell

      def initialize(copies)
        bar = C::UIProgressView.alloc.init_with_progress_view_style(C::UIProgressViewStyleDefault)
        bar.observed_progress = copies.progress
        bar.accessibility_label = copies.title
        @cell = C::UITableViewCell.alloc.init_with_style(C::UITableViewCellStyleDefault, reuse_identifier: nil)
        cell.selection_style = C::UITableViewCellSelectionStyleNone
        Kit.fill(cell.content_view, Kit.stack([Kit.label("#{copies.title}…"), bar, CopyRow.stop_button(copies)]), cell.content_view.layout_margins_guide)
      end

      # Its block isn't made here, nor with the row, since it would hold the button or the row.
      def self.stop_button(copies)
        stop = C::UIButton.button_with_configuration(C::UIButtonConfiguration.plain_button_configuration, primary_action: nil)
        stop.set_title(Named[:opening, :stop], for_state: C::UIControlStateNormal)
        stop.accessibility_label = Named[:opening, :stop_it, copies.title]
        Kit.on_change(stop, C::UIControlEventPrimaryActionTriggered, &stopping(copies))
      end

      def self.stopping(copies) = ->(_action) { copies.stop }

      def show(_thing, large: false) = nil
      def to_look_at = nil
    end

    # Puts a copy in the place of the bakery. Nobody can do anything else meanwhile, since the copy takes
    # the place of what they would work on. The bakery stays open until the copy is ready.
    class BringingBack
      # `opening` is a Bakery::Opening, and `front` as Copies has it.
      def initialize(opening, front)
        @opening = opening
        @controller, @shown = opening.door
        @front = front
      end

      # Brings back the copy at a path, once it is here, and asks for its password first if it has one. The
      # block is called once there is no more to do, with whether the copy is there, and a Notice of why it
      # isn't, or nil when somebody would rather not. After a copy that came back, the page that said how
      # far it is still covers the screens of the bakery that is gone.
      def start(path, &done)
        fetching = @opening.fetch(path) or return bring(path, &done)
        work(path, fetching, done) { bring(path, &done) }
      end

      # Whether its page covers the screens, which nothing else may cover then.
      def under_way? = !@page.nil?

      # Ends it, for a window that goes.
      def stop
        @turns&.invalidate
        @copy&.first&.stop
      end

      private

      # What to ask for the password of the copy at a path, or nil where none locks it.
      def password_wanted(path)
        @controller.ask_password(path)
        @shown.password_wanted
      end

      def bring(path, notice = password_wanted(path), &done)
        return work(path, @opening.bring_back(path), done) unless notice

        Kit.ask_password(@front.call, notice.title, notice.text, Named[:opening, :open]) do |password|
          password ? work(path, @opening.bring_back(path, password), done) : done.call(false, nil)
        end
      end

      # Shows how far a copy is. The block is called in the place of `done` when all went well and there is
      # more to do.
      def work(path, copy, done, &after)
        @copy = copy
        controller, shown = copy
        controller.begin
        return ended(path, shown, done, &after) unless shown.more

        @page = page = Kit.page(C::UIContentUnavailableConfiguration.loading_configuration, shown.title, shown.words)
        page.modal_presentation_style = C::UIModalPresentationFullScreen
        # Whoever opens an invitation just now has to finish this first.
        page.modal_in_presentation = true
        stopping = Kit.action(Named[:opening, :stop], &stopping(done))
        configure(page) do |look|
          look.button = C::UIButtonConfiguration.plain_button_configuration.tap { |button| button.title = Named[:opening, :stop] }
          look.button_properties.primary_action = stopping
        end
        # UIKit doesn't take a screen away that is still on its way in, and a copy can be back by then.
        begin_turns = -> { @turns = Copies.turns(copy) { |more| more ? say(page, shown.words) : ended(path, shown, done, page, &after) } }
        @front.call.present_view_controller(page, animated: true, completion: begin_turns)
      end

      # Made here, since a block holds the variables of the method that made it, such as the page.
      def stopping(done)
        lambda do |_action|
          stop
          close(@page) { done.call(false, nil) }
        end
      end

      def ended(path, copy, done, page = nil, &after)
        trouble = copy.trouble or return after ? close(page, &after) : came_back(page, done)
        close(page) { copy.wrong_password ? bring(path, trouble, &done) : done.call(false, trouble) }
      end

      # The bakery opens in another turn, so that somebody sees that nothing can be stopped any more.
      def came_back(page, done)
        return done.call(true, nil) unless page

        configure(page) do |look|
          look.secondary_text = Named[:opening, :opening_the_bakery]
          look.button = C::UIButtonConfiguration.plain_button_configuration
          look.button_properties.primary_action = nil
        end
        C::NSTimer.scheduled_timer_with_time_interval(Opening::SOON, repeats: false) do |_timer|
          @page = nil
          done.call(true, nil)
        end
      end

      def say(page, words)
        return if words == @said

        @said = words
        configure(page) { |look| look.secondary_text = words }
      end

      # What a view has as its configuration is a copy, which counts once the view gets it back.
      def configure(page)
        view = page.view.subviews.first_object
        look = view.configuration
        yield look
        view.configuration = look
      end

      def close(page)
        @page = nil
        page ? page.dismiss_view_controller_animated(true, completion: -> { yield }) : yield
      end
    end
  end
end
