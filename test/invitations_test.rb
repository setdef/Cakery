# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

# What the app asks CloudKit for, without an iCloud: a container of the test's takes the questions,
# and nothing leaves the Mac.
require "minitest/autorun"
require_relative "../lib/storage/icloud/invitations"
require_relative "nothing_unheard"

class InvitationsTest < Minitest::Test
  # Both databases of an account. `asked` has each question, by the database.
  class Container
    Database = Struct.new(:name, :asked) do
      def add_operation(operation) = asked << [name, operation]
    end

    attr_reader :asked

    def initialize = @asked = []
    def private_cloud_database = Database.new(:private, asked)
    def shared_cloud_database = Database.new(:shared, asked)
  end

  def setup
    @container = Container.new
    @invitations = Bakery::Invitations.new("iCloud.com.example.bakery", zone: "Bakery", container: @container)
  end

  # What a question asks for: the database, the record, its zone, and whose that is.
  def question
    database, operation = @container.asked.last
    id = operation.record_i_ds.first_object
    [database, id.record_name, id.zone_id.zone_name, id.zone_id.owner_name].map(&:to_s)
  end

  # iCloud has no such record.
  def answer_with_nothing
    @container.asked.last.last.fetch_records_completion_block.call(nil, Step::NSError.error_with_domain(Step::CKErrorDomain, code: Step::CKErrorUnknownItem, user_info: nil))
    Step.cf_run_loop_run_in_mode(Step::KCFRunLoopDefaultMode, 0.05, false)
  end

  def test_the_share_of_the_owner_s_bakery_is_in_the_private_database_and_a_guest_s_in_the_shared_one
    capture_io do
      @invitations.provide { nil }

      assert_equal ["private", Step::CKRecordNameZoneWideShare, "Bakery", Step::CKCurrentUserDefaultName].map(&:to_s), question
      @invitations.provide(%w[Bakery _ada]) { nil }

      assert_equal ["shared", Step::CKRecordNameZoneWideShare, "Bakery", "_ada"].map(&:to_s), question
    end
  end

  # The button works without a share.
  def test_what_the_button_gets_is_empty_where_icloud_has_no_share
    given = []
    capture_io { @invitations.provide { |provider| given << provider } }
    answer_with_nothing

    assert_equal [[]], given.map { |provider| provider.registered_type_identifiers.to_a }
  end

  def test_an_owner_who_has_shared_the_bakery_with_nobody_has_no_share_and_no_trouble
    given = []
    capture_io { @invitations.share("Bakery") { |share, why| given << [share, why] } }
    answer_with_nothing

    assert_equal [[nil, nil]], given
  end
end
