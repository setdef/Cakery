# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "../../bakery/people"
require_relative "../sharing"

Step.framework("CloudKit")

module Bakery
  # Who is in a bakery, by the CKShare that CloudKit keeps of it.
  class Roster
    # With a Membership, the bakery is somebody else's than of whoever has this device.
    def initialize(share, membership)
      @share = share
      @membership = membership
    end

    # Whether whoever has this device may change the bakery.
    def may_change?
      return true unless @membership

      @share.current_user_participant&.permission == Step::CKShareParticipantPermissionReadWrite
    end

    # Each of them as a Sharing::Member, by the ids that their changes have. Somebody who was
    # invited and hasn't come yet isn't among them. An empty name is one that CloudKit doesn't say.
    def members
      there = @share.participants.to_a.select { |one| one.acceptance_status == Step::CKShareParticipantAcceptanceStatusAccepted }
      there.to_h { |one| [id(one), Sharing::Member.new(name(one), one.permission == Step::CKShareParticipantPermissionReadWrite)] }.except(nil)
    end

    # The title that the bakery has for whoever is invited.
    def title = @share.object_for_key(Step::CKShareTitleKey).to_s

    private

    # CloudKit calls whoever asks by a name that stands for them, and not by their own.
    def id(participant)
      return People::OWNER if participant.role == Step::CKShareParticipantRoleOwner

      name = participant.user_identity.user_record_id&.record_name
      name == Step::CKCurrentUserDefaultName ? @membership&.me : name
    end

    def name(participant)
      parts = participant.user_identity.name_components or return ""
      Step::NSPersonNameComponentsFormatter.localized_string_from_person_name_components(parts, style: Step::NSPersonNameComponentsFormatterStyleDefault, options: 0)
    end
  end
end
