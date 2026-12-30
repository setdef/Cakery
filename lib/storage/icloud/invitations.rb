# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "../membership"
require_relative "cloud"

module Bakery
  # Lets others into a bakery through iCloud, and somebody into a bakery of another's. CloudKit
  # keeps who may come in, in a CKShare for the whole place that the bakery has there. The system's
  # own screens for inviting people take that, and OpenBakery the rest.
  #
  # Each block is called on the main thread. `why` is why something wasn't possible, as `Invitations.why`
  # has it, or nil.
  class Invitations
    # By CloudKit's errors. Any other can pass.
    REASONS = {
      Step::CKErrorNotAuthenticated => :signed_out, Step::CKErrorAccountTemporarilyUnavailable => :signed_out, Step::CKErrorManagedAccountRestricted => :restricted,
      Step::CKErrorUnknownItem => :gone, Step::CKErrorZoneNotFound => :gone, Step::CKErrorUserDeletedZone => :gone,
      Step::CKErrorPermissionFailure => :not_invited, Step::CKErrorParticipantMayNeedVerification => :not_invited,
      Step::CKErrorTooManyParticipants => :too_many, Step::CKErrorQuotaExceeded => :full, Step::CKErrorIncompatibleVersion => :old
    }.freeze

    # One of WorkTogether::REASONS for an NSError, or nil for nil. An error of CloudKit's can be only
    # that something in it went wrong.
    def self.why(error)
      return unless error

      inner = error.user_info[Step::CKPartialErrorsByItemIDKey]&.all_values&.first_object if error.domain == Step::CKErrorDomain && error.code == Step::CKErrorPartialFailure
      return why(inner) if inner

      error.domain == Step::CKErrorDomain ? REASONS.fetch(error.code, :later) : :later
    end

    # `name` is the container's, and `zone` the place in it that the bakery has.
    def initialize(name, zone:, container: Step::CKContainer.container_with_identifier(name))
      @container = container
      @zone = Step::CKRecordZoneID.alloc.init_with_zone_name(zone, owner_name: Step::CKCurrentUserDefaultName)
    end

    attr_reader :container

    def why(error) = Invitations.why(error)

    # Gives the CKShare of the bakery, or nil while its owner has shared it with nobody, and why it
    # can't say. `title` is what somebody who is invited sees of the bakery, as it is called now.
    def share(title, &done)
      find(@zone, @container.private_cloud_database) do |share, error|
        next save(name(share, title)) { |saved, _error| done.call(saved || share, nil) } if share && share.object_for_key(Step::CKShareTitleKey) != title

        why = Invitations.why(error)
        soon { done.call(share, (why unless why == :gone)) }
      end
    end

    # Gives an NSItemProvider with the CKShare of a bakery, by which the system's Collaboration button
    # knows whom to write to and to call. Nothing is in it when iCloud doesn't give one. `place` is
    # where the bakery of another's is, as WorkTogether#place has it, or nil for the owner's.
    def provide(place = nil, &done)
      zone = place ? Step::CKRecordZoneID.alloc.init_with_zone_name(place.first, owner_name: place.last) : @zone
      find(zone, place ? @container.shared_cloud_database : @container.private_cloud_database) { |share, _error| soon { done.call(provider(share)) } }
    end

    # Makes the CKShare, which lets in nobody but those whom the owner invites. The block gets it as
    # iCloud has it, or nil and the NSError, for the system's screens.
    def make(title, &) = save(name(Step::CKShare.alloc.init_with_record_zone_id(@zone), title), &)

    # Accepts an invitation, by the CKShareMetadata that the system gives an app with it. The block
    # gets the Membership, or nil and why there is none.
    def accept(metadata, &done)
      return soon { done.call(nil, :yours) } if metadata.participant_role == Step::CKShareParticipantRoleOwner

      @container.fetch_user_record_id_with_completion_handler do |me, error|
        next soon { done.call(nil, Invitations.why(error)) } unless me

        ask(Step::CKAcceptSharesOperation.alloc.init_with_share_metadatas([metadata]), @container) do |operation|
          share = why = nil
          operation.per_share_completion_block = lambda do |_metadata, accepted, reason|
            share = accepted
            why = reason
          end
          operation.accept_shares_completion_block = lambda do |whole|
            soon { share ? done.call(membership(share, me, metadata.share), nil) : done.call(nil, Invitations.why(why || whole) || :later) }
          end
        end
      end
    end

    # Takes whoever has this device out of a bakery of another's. The block gets why that wasn't
    # possible, or nil.
    def leave(membership, &done)
      zone = Step::CKRecordZoneID.alloc.init_with_zone_name(membership.zone, owner_name: membership.owner)
      ask(Step::CKModifyRecordsOperation.alloc.init_with_records_to_save(nil, record_i_ds_to_delete: [share_of(zone)]), @container.shared_cloud_database) do |operation|
        operation.modify_records_completion_block = ->(_saved, _gone, error) { soon { done.call(Invitations.why(error)) } }
      end
    end

    private

    def soon(&) = Step.on_main_async(&)
    def name(share, title) = share.tap { share.set_object(title, for_key: Step::CKShareTitleKey) }

    def share_of(zone) = Step::CKRecordID.alloc.init_with_record_name(Step::CKRecordNameZoneWideShare, zone_id: zone)

    # Gives the CKShare of a zone, or nil, and the NSError.
    def find(zone, database)
      ask(Step::CKFetchRecordsOperation.alloc.init_with_record_i_ds([share_of(zone)]), database) do |operation|
        operation.fetch_records_completion_block = ->(records, error) { yield records.to_h.values.first, error }
      end
    end

    # Only those whom the owner names come in, and not whoever has the link.
    def provider(share)
      Step::NSItemProvider.new.tap do |provider|
        options = Step::CKAllowedSharingOptions.alloc.init_with_allowed_participant_permission_options(Step::CKSharingParticipantPermissionOptionAny, allowed_participant_access_options: Step::CKSharingParticipantAccessOptionSpecifiedRecipientsOnly)
        provider.register_ck_share(share, container: @container, allowed_sharing_options: options) if share
      end
    end

    def save(share, &done)
      ask(Step::CKModifyRecordsOperation.alloc.init_with_records_to_save([share], record_i_ds_to_delete: nil), @container.private_cloud_database) do |operation|
        operation.modify_records_completion_block = ->(saved, _gone, error) { soon { done.call(saved&.first_object, error) } }
      end
    end

    # The share that somebody gets by accepting has no title. The one of the invitation can have it.
    def membership(share, me, invitation)
      zone = share.record_id.zone_id
      nobody = Membership.new(zone: zone.zone_name, owner: zone.owner_name, me: me.record_name, name: "", may_change: false)
      nobody.with(name: Roster.new(invitation, nobody).title, may_change: Roster.new(share, nobody).may_change?)
    end

    # Without a quality of service, CloudKit left such a question open for more than a minute in an
    # app that has no window (macOS 27.2.1).
    def ask(operation, where)
      yield operation
      settings = Step::CKOperationConfiguration.new
      settings.timeout_interval_for_request = settings.timeout_interval_for_resource = Cloud::LIMIT
      settings.quality_of_service = Step::NSQualityOfServiceUserInitiated
      operation.configuration = settings
      warn "Cakery: asking iCloud who is in the bakery"
      where.add_operation(operation)
    end
  end
end
