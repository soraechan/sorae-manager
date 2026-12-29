# frozen_string_literal: true
require_relative "../../../lib/sorae_manager/pond_lifecycle"
module ::Jobs
  class SoraeManagerArchiveCleanup < ::Jobs::Scheduled
    every 1.hour
    def execute(_args)
      return unless SiteSetting.sorae_manager_enabled && ::SoraeManager.live_available?
      ::SoraeManager::Profile.where.not(archived_at: nil).where("purge_at <= ?", 3.days.from_now).find_each do |profile|
        begin
          ::SoraeManager::PondLifecycle.process_archive!(profile.pond_id)
        rescue ActiveRecord::RecordNotFound
          next
        rescue StandardError => e
          Rails.logger.warn("Sorae archive cleanup pond #{profile.pond_id}: #{e.class}")
        end
      end
    end
  end
end
