# frozen_string_literal: true

#--
# SPDX-FileCopyrightText: 2026 setdef <kerrick@setdef.com>
# SPDX-License-Identifier: MIT-0
#++

require "step"
require_relative "../portions"
require_relative "../../devices/log"
require_relative "roster"

Step.framework("CloudKit")

module Bakery
  # A bakery in iCloud, for Sharing, whose thread is the main one: in the private database of its
  # owner, or for a guest, in the shared database that CloudKit gives them of it. A
  # change is a record of its own, and so is a photo. CloudKit's CKSyncEngine sends and
  # fetches them, and remembers where it was. It does so when it is told to, since one that
  # does so by itself takes a lost notification for no news.
  #
  # CloudKit calls back on other threads. An app without the entitlement for the container
  # ends as it asks for one, so whoever makes a Cloud has to know that the app has it.
  class Cloud
    ZONE = "Bakery"
    CHANGE = "Change"
    PHOTO = "Photo"
    # How long to wait for an answer before iCloud counts as out of reach, in seconds.
    LIMIT = 15

    # What becomes of something that CloudKit refused, for Sharing#refused. Any other
    # error can pass.
    REFUSALS = {
      Step::CKErrorServerRecordChanged => :taken, Step::CKErrorZoneNotFound => :nowhere, Step::CKErrorUserDeletedZone => :nowhere, Step::CKErrorQuotaExceeded => :full,
      Step::CKErrorPermissionFailure => :forbidden, Step::CKErrorIncompatibleVersion => :old, Step::CKErrorLimitExceeded => :never, Step::CKErrorInvalidArguments => :never, Step::CKErrorServerRejectedRequest => :never
    }.freeze

    attr_accessor :sharing

    # `name` is the container's, and `zone` the place in it that the bakery has. With a
    # Membership, the bakery is somebody else's.
    def initialize(name, zone:, membership: nil)
      @container = Step::CKContainer.container_with_identifier(name)
      @membership = membership
      @database = membership ? @container.shared_cloud_database : @container.private_cloud_database
      @zone = Step::CKRecordZoneID.alloc.init_with_zone_name(membership&.zone || zone, owner_name: membership&.owner || Step::CKCurrentUserDefaultName)
      # Records of iCloud's that have another text now, by their names.
      @answers = {}
    end

    def soon(&) = Step.on_main_async(&)

    # Finds out whose iCloud it is, whether it has a bakery, and whether one of the names is
    # there. The block gets a Sharing::Found, or :signed_out, or :unreachable.
    def look(names, &found)
      warn "Cakery: asking iCloud for the bakery"
      @container.account_status_with_completion_handler do |status, _error|
        case status
        when Step::CKAccountStatusAvailable then find_owner(names, found)
        when Step::CKAccountStatusNoAccount, Step::CKAccountStatusRestricted then soon { found.call(:signed_out) }
        else soon { found.call(:unreachable) }
        end
      end
    end

    # Begins to send and to fetch. `place` is the last that Sharing#place got.
    def open(place)
      close
      state = place && Step::NSKeyedUnarchiver.unarchived_object_of_class(Step::CKSyncEngineStateSerialization, from_data: place)
      @courier = Courier.new(sharing, self, @zone, @membership)
      settings = Step::CKSyncEngineConfiguration.alloc.init_with_database(@database, state_serialization: state, delegate: @courier)
      settings.automatically_sync = false
      @engine = Step::CKSyncEngine.alloc.init_with_configuration(settings)
    end

    # The engine can still be in the middle of something, which nobody hears of then.
    def close
      @courier&.sharing = nil
      @engine&.cancel_operations_with_completion_handler { nil }
      @engine = @courier = nil
      @answers.clear
    end

    # Fetches what is new, and sends what still waits, such as after the network was away.
    def fetch
      engine = @engine
      engine&.fetch_changes_with_completion_handler do |error|
        # An engine that was closed meanwhile has an error of its own.
        soon { sharing.reached(error.nil?) if engine == @engine }
        send_soon
      end
    end

    def make
      zone = Step::CKRecordZone.alloc.init_with_zone_id(@zone)
      @engine.state.add_pending_database_changes([Step::CKSyncEnginePendingZoneSave.alloc.init_with_zone(zone)])
      send_soon
    end

    def offer(names)
      @engine.state.add_pending_record_zone_changes(names.map { |name| pending(name, sharing.parcel(name)) })
      send_soon
    end

    # Writes a text into what iCloud has under the name that it refused last.
    def answer(name, text) = @answers[name] = write(@theirs, text)

    # The record for a name, for the engine to send, or nil.
    def record(name)
      return @answers.delete(name) if @answers.key?(name)

      parcel = sharing.parcel(name)
      case parcel&.kind
      when :change then write(blank(CHANGE, name), parcel.content)
      when :photo then blank(PHOTO, name).tap { |record| record.set_object(Step::CKAsset.alloc.init_with_file_url(Step::NSURL.file_url_with_path(parcel.content)), for_key: "picture") }
      end
    end

    # What a record has, or nil when this version of the app doesn't know such a one.
    def self.parcel(record)
      kind, content = case record.record_type
                      when CHANGE then [:change, record.encrypted_values.object_for_key("text")]
                      when PHOTO then [:photo, record.object_for_key("picture")&.file_url&.path]
                      end
      Parcel.new(kind, record.record_id.record_name, content) if content
    end

    def refused(record, error)
      @theirs = (error.user_info[Step::CKRecordChangedErrorServerRecordKey] if error.code == Step::CKErrorServerRecordChanged)
      sharing.refused(record.record_id.record_name, REFUSALS.fetch(error.code, :later), @theirs && Cloud.parcel(@theirs)&.content)
    end

    private

    # Once for all that happens in a turn, and never in the middle of a message of the
    # engine's, which CloudKit forbids.
    def send_soon
      return if @sends

      @sends = true
      soon do
        @sends = false
        @engine&.send_changes_with_completion_handler { |_error| nil }
      end
    end

    def find_owner(names, found)
      @container.fetch_user_record_id_with_completion_handler do |id, _error|
        next soon { found.call(:unreachable) } unless id

        find_zone do |stands|
          next find(names, id.record_name, found) if stands == :there

          soon { found.call(stands ? Sharing::Found.new(owner: id.record_name, bakery: false, deleted: stands == :deleted, ours: false, mark: nil) : :unreachable) }
        end
      end
    end

    # Gives :there, :deleted, or :never, or nil when iCloud doesn't answer. Its history has a zone
    # that was deleted and made again among those that are there alone.
    def find_zone(&found)
      stands = :never
      note = ->(zone, how) { stands = how if zone == @zone && stands != :there }
      add(Step::CKFetchDatabaseChangesOperation.alloc.init_with_previous_server_change_token(nil)) do |operation|
        operation.record_zone_with_id_changed_block = ->(zone) { note.call(zone, :there) }
        operation.record_zone_with_id_was_deleted_block = operation.record_zone_with_id_was_purged_block = ->(zone) { note.call(zone, :deleted) }
        operation.record_zone_with_id_was_deleted_due_to_user_encrypted_data_reset_block = ->(zone) { note.call(zone, :deleted) }
        operation.fetch_database_changes_completion_block = ->(_place, _more, error) { found.call(error ? nil : stands) }
      end
    end

    def find(names, owner, found)
      add(Step::CKFetchRecordsOperation.alloc.init_with_record_i_ds([Outbox::MARK, Step::CKRecordNameZoneWideShare, *names].map { |name| id(name) })) do |operation|
        operation.fetch_records_completion_block = lambda do |records, error|
          known = error.nil? || error.code == Step::CKErrorPartialFailure
          there = records.to_h.to_h { |id, record| [id.record_name, record] }
          mark = there.delete(Outbox::MARK)&.then { |record| Cloud.parcel(record)&.content }
          roster = there.delete(Step::CKRecordNameZoneWideShare)&.then { |share| Roster.new(share, @membership) }
          soon do
            next found.call(:unreachable) unless known

            found.call(Sharing::Found.new(owner:, bakery: true, deleted: false, ours: there.any?, mark:, may_change: roster.nil? || roster.may_change?))
            sharing.shared_with(roster&.members || {})
          end
        end
      end
    end

    def add(operation)
      yield operation
      settings = Step::CKOperationConfiguration.new
      settings.timeout_interval_for_request = settings.timeout_interval_for_resource = LIMIT
      settings.quality_of_service = Step::NSQualityOfServiceUserInitiated
      operation.configuration = settings
      @database.add_operation(operation)
    end

    def pending(name, parcel)
      Step::CKSyncEnginePendingRecordZoneChange.alloc.init_with_record_id(id(name), type: parcel&.kind == :gone ? Step::CKSyncEnginePendingRecordZoneChangeTypeDeleteRecord : Step::CKSyncEnginePendingRecordZoneChangeTypeSaveRecord)
    end

    def id(name) = Step::CKRecordID.alloc.init_with_record_name(name, zone_id: @zone)
    def blank(type, name) = Step::CKRecord.alloc.init_with_record_type(type, record_id: id(name))
    # CloudKit encrypts it before it leaves the device.
    def write(record, text) = record.tap { record.encrypted_values.set_object(text, for_key: "text") }

    # The engine's delegate. The engine waits for the end of each method, and takes what it
    # told as told, whatever became of it. So each does all of its work on the main thread
    # before it returns, and whatever goes wrong there stops the sharing, which then goes on
    # from the last state that was kept. The hundreds of records that can arrive at once take
    # several turns of that thread, with the engine waiting.
    class Courier < Step::NSObject
      adopt :CKSyncEngineDelegate

      attr_accessor :sharing

      def initialize(sharing, cloud, zone, membership)
        super()
        @sharing = sharing
        @cloud = cloud
        @zone = zone
        @membership = membership
        @portions = Portions.new
      end

      def sync_engine(engine, handle_event: nil, next_record_zone_change_batch_for_context: nil)
        case handle_event
        when nil then in_turn { batch(engine) if next_record_zone_change_batch_for_context }
        when Step::CKSyncEngineFetchedRecordZoneChangesEvent then arrived(handle_event)
        else in_turn { hear(handle_event) }
        end
      end

      private

      def in_turn
        Step.on_main do
          yield if sharing
        rescue StandardError => e
          Log.new("sharing").error(e, public: "The sharing stopped.")
          sharing&.failed(e)
          nil
        end
      end

      # What nobody has any more is no longer pending.
      def batch(engine)
        pending = engine.state.pending_record_zone_changes
        return if pending.count.zero?

        missing = []
        made = Step::CKSyncEngineRecordZoneChangeBatch.alloc.init_with_pending_changes(pending) { |id| @cloud.record(id.record_name).tap { |record| missing << id.record_name unless record } }
        engine.state.remove_pending_record_zone_changes(pending.to_a.select { |one| missing.include?(one.record_id.record_name) }) if missing.any?
        made
      end

      def hear(event)
        case event
        when Step::CKSyncEngineStateUpdateEvent then sharing.place(kept(event.state_serialization))
        when Step::CKSyncEngineAccountChangeEvent then sharing.signed_in(event.current_user&.record_name)
        when Step::CKSyncEngineFetchedDatabaseChangesEvent then sharing.removed if gone?(event)
        when Step::CKSyncEngineDidFetchRecordZoneChangesEvent then sharing.fetched if event.zone_id == @zone && event.error.nil?
        when Step::CKSyncEngineSentDatabaseChangesEvent then sharing.made if event.saved_zones.any? { |one| one.zone_id == @zone }
        when Step::CKSyncEngineSentRecordZoneChangesEvent then sent(event)
        when Step::CKSyncEngineWillFetchChangesEvent then warn "Cakery: fetching what other devices shared"
        when Step::CKSyncEngineWillSendChangesEvent then warn "Cakery: sending changes to iCloud"
        end
      end

      def kept(state) = Step::NSKeyedArchiver.archived_data_with_root_object(state, requiring_secure_coding: true).then { |data| data.bytes.read_bytes(data.length) }

      def arrived(event)
        shares, records = event.modifications.select { |one| ours?(one.record_id) }.partition { |record| record.is_a?(Step::CKShare) }
        shares.each { |share| in_turn { roster(Roster.new(share, @membership)) } }
        parcels = records.map { |record| Cloud.parcel(record) }
        @portions.each(parcels) { |some| in_turn { sharing.arrived(some.compact, strange: some.include?(nil)) } }
        gone = event.deletions.map(&:record_id).select { |id| ours?(id) }.map(&:record_name)
        # Its owner shares it with nobody any more.
        in_turn { sharing.shared_with({}) } if gone.delete(Step::CKRecordNameZoneWideShare)
        in_turn { sharing.arrived([], gone:) } if gone.any?
      end

      # Who is in the bakery has changed, or what one of them may do.
      def roster(roster)
        sharing.allowed(roster.may_change?)
        sharing&.shared_with(roster.members)
      end

      def sent(event)
        saved = event.saved_records.filter_map { |record| Cloud.parcel(record) }.to_h { |parcel| [parcel.name, parcel.kind == :photo ? Outbox::THERE : parcel.content] }
        # What was deleted already can't be deleted again.
        gone, failed = event.failed_record_deletes.to_h.partition { |_, error| error.code == Step::CKErrorUnknownItem }
        gone = [*event.deleted_record_i_ds, *gone.map(&:first)].to_h { |id| [id.record_name, Outbox::GONE] }
        sharing.sent({ **saved, **gone }) if saved.any? || gone.any?
        failed.each { |id, _| sharing&.refused(id.record_name, :later) }
        event.failed_record_saves.each { |one| sharing && @cloud.refused(one.record, one.error) }
      end

      # One that was made again is among both.
      def gone?(event) = event.deletions.any? { |one| one.zone_id == @zone } && event.modifications.none? { |one| one.zone_id == @zone }
      def ours?(id) = id.zone_id == @zone
    end
  end
end
