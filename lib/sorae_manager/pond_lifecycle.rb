# frozen_string_literal: true
require_relative "operations"

module ::SoraeManager
  # No global deletes. Serialize with the ordinary Manager command lock first.
  class PondLifecycle
    ACTIVE = %w[open closed running settling].freeze

    def self.with_target(id)
      profile = Profile.find_by(pond_id: id)
      if profile
        profile.with_lock do
          pond = ::SoraeTournaments::Pond.lock.find(id)
          yield pond, profile
        end
      else
        ::SoraeTournaments::Pond.transaction do
          pond = ::SoraeTournaments::Pond.lock.find(id)
          raise Conflict, "Hồ vừa được kích hoạt, hãy thử lại." if Profile.exists?(pond_id: id)
          yield pond, nil
        end
      end
    end

    def self.audit!(pond, actor_id, operation, details = {})
      AdminAudit.create!(pond_id: pond.id, actor_id: actor_id, operation: operation, details: details)
    end

    def self.ensure_idle!(pond, profile)
      tournaments = pond.tournaments.order(:id).lock.to_a
      if (profile && (profile.visits.where(status: "open").exists? || profile.bookings.where(status: "reserved").exists?)) ||
          tournaments.any? { |t| !t.deleted_at && ACTIVE.include?(t.status) }
        raise RuleError, "Hoàn tất lượt câu, đặt ô và chương trình trước khi lưu trữ."
      end
    end

    def self.perform!(id, actor, operation, confirmation: nil)
      with_target(id) do |pond, profile|
        raise Discourse::InvalidAccess unless ::SoraeManager.owner_allowed?(actor) && (actor.admin? || pond.owner_id == actor.id)
        case operation
        when "hide", "show"
          pond.update!(manager_hidden: operation == "hide")
        when "archive"
          raise RuleError, "Hồ đã lưu trữ." if profile&.archived_at
          ensure_idle!(pond, profile)
          profile ||= Profile.create!(pond_id: pond.id)
          profile.update!(archived_at: Time.current, purge_at: 15.days.from_now, archive_notice_at: nil, revision: profile.revision + 1)
        when "restore"
          raise RuleError, "Hồ không lưu trữ." unless profile&.archived_at
          profile.update!(archived_at: nil, purge_at: nil, archive_notice_at: nil, revision: profile.revision + 1)
        when "reset", "purge"
          raise Discourse::InvalidAccess unless actor.admin?
          raise RuleError, "Nhập chính xác tên hồ để xác nhận xóa vĩnh viễn." unless confirmation.is_a?(String) && confirmation == pond.name
          erase!(pond, profile, actor.id, operation == "purge")
          next
        else
          raise RuleError, "Thao tác không hợp lệ."
        end
        audit!(pond, actor.id, operation)
      end
    end

    def self.erase!(pond, profile, actor_id, purge)
      tournaments = pond.tournaments.order(:id).lock.to_a
      raise RuleError, "SORAE SAFE: Hồ có hồ sơ đang được lưu giữ. Không xóa dữ liệu." if tournaments.any? { |t| t.respond_to?(:safe_hold) && t.safe_hold }
      ids = tournaments.map(&:id)
      # Refuse corrupt or cross-pond links rather than deleting any other pond's data.
      own_visits = profile ? profile.visits.select(:id) : Visit.none.select(:id)
      if TournamentVisit.where(tournament_id: ids).where.not(visit_id: own_visits).exists?
        raise RuleError, "Có liên kết giải với hồ khác; cần kiểm tra dữ liệu trước khi xóa."
      end
      [Booking, ProgramFinance, Income, Expense, FishDocument].each do |model|
        next unless model.column_names.include?("tournament_id")
        scope = model.where(tournament_id: ids)
        scope = scope.where.not(profile_id: profile.id) if profile
        raise RuleError, "Có dữ liệu chương trình thuộc hồ khác." if scope.exists?
      end
      weighings = ::SoraeTournaments::Weighing
      if weighings.column_names.include?("manager_visit_id")
        if weighings.where(tournament_id: ids).where.not(manager_visit_id: nil).where.not(manager_visit_id: own_visits).exists? ||
            weighings.where(manager_visit_id: own_visits).where.not(tournament_id: ids).exists?
          raise RuleError, "Có lượt cân liên kết hồ khác. Không thể xóa an toàn."
        end
      end
      counts = { tournaments: ids.size, visits: profile ? profile.visits.count : 0 }
      if profile
        profile.ring_movements.delete_all
        profile.reward_claims.delete_all
        profile.fish_movements.delete_all
        FishSettlement.where(fish_document_id: profile.fish_documents.select(:id)).delete_all
        profile.fish_documents.delete_all
        profile.manual_debts.delete_all
        profile.day_closes.delete_all
        profile.expenses.delete_all
        profile.incomes.delete_all
        profile.program_finances.delete_all
        profile.bookings.delete_all
        [Payment, Line, Catch, TournamentVisit].each { |model| model.where(visit_id: own_visits).delete_all }
        profile.visits.delete_all
        profile.customers.delete_all
        profile.events.delete_all
        images = PrivateImage.where(profile_id: profile.id)
        images = images.where.not(id: profile.reward_rules.where.not(sample_image_id: nil).select(:sample_image_id)) unless purge
        images.delete_all
        if purge
          profile.reward_rules.delete_all
          profile.fish_types.delete_all
          profile.products.delete_all
          profile.categories.delete_all
          profile.plans.delete_all
          profile.members.delete_all
          profile.destroy!
        else
          profile.fish_types.update_all(stock_grams: 0, stock_cost: 0, inventory_ready: false)
          profile.update!(revision: profile.revision + 1)
        end
      end
      # Destroy references via callbacks; never directly delete shared Upload records.
      tournaments.each(&:destroy!)
      audit!(pond, actor_id, purge ? "purge" : "reset", counts)
      pond.destroy! if purge
    end

    def self.process_archive!(id, now: Time.current)
      with_target(id) do |pond, profile|
        next unless profile&.archived_at && profile.purge_at
        if profile.purge_at <= now
          next if TournamentBridge.safe_supported? && pond.tournaments.where(safe_hold: true).exists?
          ensure_idle!(pond, profile)
          erase!(pond, profile, Discourse.system_user.id, true)
        elsif profile.purge_at <= now + 3.days && !profile.archive_notice_at
          owner = pond.owner
          if owner && owner.active? && !owner.staged?
            PostCreator.create!(Discourse.system_user, title: "SORAE: Hồ lưu trữ sắp bị xóa",
              raw: "Hồ lưu trữ ID #{pond.id} sẽ bị xóa vĩnh viễn vào #{profile.purge_at.in_time_zone('Asia/Ho_Chi_Minh').strftime('%d/%m/%Y %H:%M')} (giờ Việt Nam). Nếu cần giữ dữ liệu, hãy khôi phục trong SORAE Manager trước thời hạn.",
              archetype: Archetype.private_message, target_usernames: owner.username)
          end
          profile.update!(archive_notice_at: now)
        end
      end
    end
  end
end
