# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

module Bakery
  module MacOS
    # Has macOS ask an owner whom to invite and what each may do, and whom to take out. The app sends
    # nothing itself.
    class Inviting < Step::NSObject
      adopt :NSCloudSharingServiceDelegate, :NSSharingServiceDelegate

      # Only those whom the owner names come in, and not whoever has the link.
      OPTIONS = Step::NSCloudKitSharingServiceAllowPrivate | Step::NSCloudKitSharingServiceAllowReadOnly | Step::NSCloudKitSharingServiceAllowReadWrite

      # `invitations` is an Invitations, `people` the controller and the view model of who is in the bakery, and `share`
      # the same of how it is shared. The block hears of a Notice when something went wrong.
      def initialize(invitations, people, share, &trouble)
        super()
        @invitations = invitations
        @people = people
        @share = share
        @trouble = trouble
      end

      # Opens at a button.
      def open(button)
        @button = button
        @invitations.share(Looked.at(@people).bakery) { |share, why| why ? fail_for(why) : show(share) }
      end

      # What macOS shows. Until the owner has invited somebody, iCloud keeps nothing of it, and
      # makes that as macOS asks.
      def provider(share)
        Step::NSItemProvider.new.tap do |provider|
          next provider.register_cloud_kit_share(share, container: @invitations.container) if share

          provider.register_cloud_kit_share_with_preparation_handler do |ready|
            @invitations.make(Looked.at(@people).bakery) { |made, error| ready.call(made, @invitations.container, error) }
          end
        end
      end

      def options_for_sharing_service(_service, share_provider:) = OPTIONS

      def anchoring_view_for_sharing_service(_service, show_relative_to_rect:, preferred_edge:)
        show_relative_to_rect[0] = @button.bounds
        preferred_edge[0] = Step::NSMaxYEdge
        @button
      end

      # The other methods of both protocols start with sharingService:, so in Ruby they are one. The
      # sharing hears from iCloud who is in the bakery then.
      def sharing_service(_service, did_complete_for_items: nil, error: nil, did_save_share: nil, did_stop_sharing: nil)
        fail_for(@invitations.why(error)) if error && !canceled?(error)
        @share.first.look_again(at_once: true)
      end

      private

      def show(share)
        service = Step::NSSharingService.sharing_service_named(Step::NSSharingServiceNameCloudSharing) or return
        # It is gone with its window otherwise.
        @service = service
        service.delegate = self
        service.perform_with_items([provider(share)])
      end

      def canceled?(error) = error.domain == Step::NSCocoaErrorDomain && error.code == Step::NSUserCancelledError

      def fail_for(why)
        controller, people = @people
        controller.not_invited(why)
        @trouble.call(people.not_invited)
      end
    end
  end
end
