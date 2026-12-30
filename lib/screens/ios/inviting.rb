# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require_relative "kit"

module Bakery
  module IOS
    # Has iOS ask an owner whom to invite and what each may do, and whom to take out. The app sends
    # nothing itself.
    class Inviting < C::NSObject
      adopt :UICloudSharingControllerDelegate

      # `invitations` is an Invitations, `people` the controller and the view model of who is in the bakery, and `share`
      # the controller of how it is shared.
      def initialize(invitations, people, share)
        super()
        @invitations = invitations
        @people = people
        @share = share
      end

      # Opens over a screen, at a view of it. Until the owner has invited somebody, iCloud keeps
      # nothing of it, and iOS has another screen for that.
      def open(screen, source)
        @screen = screen
        @invitations.share(Kit.looked(@people).bakery) do |share, why|
          next fail_for(why) if why

          sheet = share ? people_in(share) : invitation
          sheet.popover_presentation_controller&.source_item = source
          screen.present_view_controller(sheet, animated: true, completion: nil)
        end
      end

      # Who was invited, to change what each may do and to take them out.
      def people_in(share)
        C::UICloudSharingController.alloc.init_with_share(share, container: @invitations.container).tap do |sheet|
          sheet.available_permissions = C::UICloudSharingPermissionAllowPrivate | C::UICloudSharingPermissionAllowReadOnly | C::UICloudSharingPermissionAllowReadWrite
          sheet.delegate = self
        end
      end

      # The first invitation. Only those whom the owner names come in, and not whoever has the link.
      def invitation
        provider = C::NSItemProvider.new
        provider.register_ck_share_with_container(@invitations.container, allowed_sharing_options: C::CKAllowedSharingOptions.alloc.init_with_allowed_participant_permission_options(C::CKSharingParticipantPermissionOptionAny, allowed_participant_access_options: C::CKSharingParticipantAccessOptionSpecifiedRecipientsOnly), preparation_handler: method(:prepare))
        hear(C::UIActivityViewController.alloc.init_with_activity_items_configuration(C::UIActivityItemsConfiguration.alloc.init_with_item_providers([provider])))
      end

      # Hears from the sheet how the invitation ended. Whoever changed their mind needs no telling.
      def hear(sheet)
        sheet.completion_with_items_handler = ->(_activity, _done, _items, error) { ended((@invitations.why(error) unless canceled?(error))) }
        sheet
      end

      def item_title_for_cloud_sharing_controller(_sheet) = Kit.looked(@people).bakery
      def cloud_sharing_controller(_sheet, failed_to_save_share_with_error:) = ended(@invitations.why(failed_to_save_share_with_error))
      def cloud_sharing_controller_did_save_share(_sheet) = ended(nil)
      def cloud_sharing_controller_did_stop_sharing(_sheet) = ended(nil)

      private

      def prepare(ready) = @invitations.make(Kit.looked(@people).bakery) { |share, error| ready.call(share, error) }

      def canceled?(error) = error && error.domain == C::NSCocoaErrorDomain && error.code == C::NSUserCancelledError

      # The sharing hears from iCloud who is in the bakery then.
      def ended(why)
        fail_for(why) if why
        @share.look_again(at_once: true)
      end

      def fail_for(why)
        controller, people = @people
        controller.not_invited(why)
        notice = people.not_invited
        front = @screen
        front = front.presented_view_controller while front.presented_view_controller
        Kit.tell(front, notice.title, notice.text)
      end
    end
  end
end
