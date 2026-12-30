# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

Step.framework("Security")

module Bakery
  module MacOS
    # The way to iCloud, or nil in an app that wasn't signed for a container, such as the one
    # that runs from a clone. With a Membership, it is the way to somebody else's bakery.
    def self.icloud(membership = nil)
      name = container or return
      require_relative "../../storage/icloud/cloud"
      Cloud.new(name, zone: trial.name(Cloud::ZONE), membership:)
    end

    # What lets others into this Mac's bakery, and somebody here into theirs, or nil in the same app.
    def self.invitations
      name = container or return
      require_relative "../../storage/icloud/cloud"
      require_relative "../../storage/icloud/invitations"
      Invitations.new(name, zone: trial.name(Cloud::ZONE))
    end

    # The name of the container that the app is signed for, or nil. CloudKit ends an app that asks for
    # a container without that, so this looks at the app's entitlements first. The name is there
    # and nowhere else.
    def self.container
      app = Step.sec_task_create_from_self(nil)
      services, containers = %w[services container-identifiers].map { |name| Step.sec_task_copy_value_for_entitlement(app, "com.apple.developer.icloud-#{name}", nil).to_a }
      containers.first if services.include?("CloudKit")
    end
  end
end
