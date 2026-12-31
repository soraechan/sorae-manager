# frozen_string_literal: true

module ::SoraeManager
  # Manager commands hold the profile lock first, then the Live tournament lock.
  # Live never acquires a profile lock; its reporting only reads links under tournament lock.
  class TournamentBridge
    def self.supported?
      defined?(::SoraeTournaments::Tournament) &&
        ::SoraeTournaments::Tournament.column_names.include?("manager_managed")
    end

    def self.full_supported?
      supported? && defined?(::SoraeTournaments::MANAGER_PROTOCOL) && ::SoraeTournaments::MANAGER_PROTOCOL >= 2
    end

    def self.require!(condition, message)
      raise RuleError, message unless condition
    end

    def self.check_capacity!(profile, count)
      return unless supported?
      require!(!::SoraeTournaments::Tournament.where(pond_id: profile.pond_id, manager_managed: true, deleted_at: nil, status: %w[open running settling]).where.not(capacity: count).exists?,
        "Có chương trình dùng sơ đồ chung. Kết thúc chương trình trước khi đổi số ô.")
    end

    def self.event_scope(profile)
      ::SoraeTournaments::Tournament.where(pond_id: profile.pond_id, owner_id: profile.pond.owner_id)
    end

    # Reuse seats only when the Live version can preserve competition results
    # by visit. Daily events and ordinary fishing remain reusable.
    def self.check_competition_seat!(t, seat, preserve: false)
      require!(!t.respond_to?(:excluded_seat?) || !t.excluded_seat?(seat), "Ô không tham gia giải đấu. Có thể nhận ô độc lập không liên kết giải.")
      return unless t.competition? && %w[running settling].include?(t.status)
      cutoff = t.actual_started_at || t.starts_at
      released = TournamentVisit.where(tournament_id: t.id, seat: seat).where.not(released_at: nil)
      prior = released.where("released_at >= ?", cutoff).exists?
      scored = released.exists? && t.weighings.valid_records.exists?(seat: seat)
      old_award = t.live? && (t.manual_award_results.values.any? { |r| r["seat"].to_i == seat } ||
        t.confirmed_auto_awards.values.any? { |r| r.dig("result", "seat").to_s.to_i == seat })
      return unless prior || scored || old_award
      require!(t.live? && full_supported? && ::SoraeTournaments::MANAGER_PROTOCOL >= 4 && defined?(::SoraeTournaments::Participation), "Cần cập nhật SORAE TRỰC TIẾP hỗ trợ nhiều lượt trên cùng ô.")
      # Only stamp historical awards under the tournament lock, and never
      # affect the old visit, fish, gift, or invoice rows.
      begin
        ::SoraeTournaments::Participation.new(t).preserve_before_reuse!(seat) if preserve
      rescue ArgumentError => e
        raise RuleError, e.message
      end
    end

    def self.book!(profile, booking, actor)
      return if booking.tournament_id.nil?
      require!(full_supported?, "Cần cập nhật SORAE TRỰC TIẾP v0.1.28 để đồng bộ đặt ô.")
      t = event_scope(profile).where(deleted_at: nil).find(booking.tournament_id)
      t.with_lock do
        require!(t.live? && %w[open running].include?(t.status) && Time.current < t.ends_at,
          "Chương trình không còn nhận đặt ô.")
        require!(booking.seat.between?(1, [t.capacity, profile.seat_count].min), "Ô không có trong cả sơ đồ hồ và giải đấu.")
        require!(booking.arrival_at < t.ends_at, "Giờ đến phải trước giờ hết chương trình.")
        require!(!t.respond_to?(:entries) || !t.entries.where(received_at: nil).exists?(seat: booking.seat), "Ô đã bốc cho suất đăng ký, nhận ô từ danh sách giải.")
        require!(!t.seat_assignments.booked.exists?(seat: booking.seat), "Ô giải đã có khách hoặc được đặt trước.")
        check_competition_seat!(t, booking.seat)
        row = t.seat_assignments.find_or_initialize_by(seat: booking.seat)
        # Booking names/notes never copied into the public Live system.
        row.update!(reserved: true, occupied: false, reservation_name: nil, reservation_note: nil,
          reservation_at: booking.arrival_at, updated_by_id: actor.id)
        t.update!(manual_count: [t.manual_count,t.seat_assignments.booked.count].max)
        log!(t, "reserve", booking.seat, actor, nil, nil)
      end
    end

    def self.cancel_booking!(profile, booking, actor)
      return if booking.tournament_id.nil?
      t = event_scope(profile).find(booking.tournament_id)
      t.with_lock do
        row = t.seat_assignments.find_by!(seat: booking.seat)
        require!(row.reserved? && !row.occupied?, "Ô giữ chỗ trong giải đã thay đổi.")
        row.update!(reserved: false, reservation_name: nil, reservation_note: nil, reservation_at: nil, updated_by_id: actor.id)
        log!(t, "unreserve", booking.seat, actor, nil, nil)
      end
    end

    def self.move_booking!(profile, booking, target, actor)
      return if booking.tournament_id.nil?
      t = event_scope(profile).find(booking.tournament_id)
      t.with_lock do
        require!(target.between?(1, [t.capacity, profile.seat_count].min), "Ô đích không có trong cả sơ đồ hồ và giải đấu.")
        require!(%w[open running].include?(t.status) && !t.seat_assignments.booked.exists?(seat: target), "Không đổi ô đặt của giải đã hết giờ hoặc ô đích không trống.")
        require!(!t.respond_to?(:entries) || !t.entries.where(received_at: nil).exists?(seat: target), "Ô đích đã bốc cho suất đăng ký.")
        check_competition_seat!(t, target)
        row = t.seat_assignments.find_by!(seat: booking.seat)
        require!(row.reserved? && !row.occupied?, "Ô đặt giải đã thay đổi.")
        dest = t.seat_assignments.find_or_initialize_by(seat: target)
        dest.update!(reserved: true, occupied: false, reservation_name: nil, reservation_note: nil, reservation_at: booking.arrival_at, updated_by_id: actor.id)
        row.update!(reserved: false, reservation_name: nil, reservation_note: nil, reservation_at: nil, updated_by_id: actor.id)
        log!(t, "move_reservation", booking.seat, actor, nil, nil, target)
      end
    end

    def self.edit_session!(visit, start_at, end_at, actor)
      with_link(visit) do |t, link, row|
        next unless row
        # Never invalidate or silently move fish onto a different financial visit.
        fish = t.weighings.valid_records.where(manager_visit_id: visit.id)
        require!(!fish.where("COALESCE(catch_confirmed_from,caught_at,weighed_at) < ? OR COALESCE(catch_confirmed_until,caught_at,weighed_at) > ?", start_at, end_at).exists?,
          "Giờ mới không bao trùm toàn bộ cá đã ghi của lượt.")
        row.update!(session_starts_at: start_at, session_ends_at: end_at, updated_by_id: actor.id)
        log!(t, "edit_session", link.seat, actor, start_at, end_at)
      end
    end

    # Connect a known completed visit retrospectively; no new charges are made.
    def self.link_history!(profile, visit, event_id, actor)
      require!(supported?, "Cần cập nhật SORAE TRỰC TIẾP.")
      t = event_scope(profile).find(event_id)
      t.with_lock do
        require!(t.deleted_at.nil? && %w[running settling finished].include?(t.status), "Chỉ đối soát chương trình đã/đang thi đấu.")
        require!(visit.closed_at && visit.started_at < t.ends_at && visit.closed_at > t.starts_at && visit.seat <= t.capacity, "Lượt đã trả ô không giao thời gian giải.")
        require!(t.live? || (t.drawn_at && t.approved.exists?(seat: visit.seat)), "Ô đăng ký chưa được duyệt và bốc thăm.")
        require!(!t.respond_to?(:excluded_seat?) || !t.excluded_seat?(visit.seat), "Ô không tham gia giải đấu.")
        require!(visit.seat == visit.initial_seat, "Lượt từng đổi ô cần đối soát thủ công.")
        require!(!visit.tournament_links.exists?, "Lượt đã liên kết giải.")
        overlapping = TournamentVisit.where(tournament_id: t.id, seat: visit.seat).joins(:visit)
          .where("sorae_manager_visits.started_at < ? AND (sorae_manager_tournament_visits.released_at IS NULL OR sorae_manager_tournament_visits.released_at > ?)", visit.closed_at, visit.started_at)
        require!(!overlapping.exists?, "Trùng thời gian với lượt đã liên kết. Không gán tự động.")
        link = visit.tournament_links.create!(tournament_id: t.id, seat: visit.seat, released_at: visit.closed_at)
        # Only link catches whose entire documented interval fits this visit.
        count = t.weighings.where(seat: visit.seat, manager_visit_id: nil)
          .where("COALESCE(catch_confirmed_from,caught_at,weighed_at) >= ? AND COALESCE(catch_confirmed_until,caught_at,weighed_at) <= ?", visit.started_at, visit.closed_at)
          .update_all(manager_visit_id: visit.id, updated_at: Time.current)
        { link_id: link.id, visit_id: visit.id, tournament_id: t.id, linked_fish: count, actor_id: actor.id }
      end
    end

    def self.link!(profile, visit, event_id, actor, fee_mode: "base", surcharge: 0, booking: nil)
      require!(supported?, "Cần cập nhật SORAE TRỰC TIẾP v0.1.27.")
      t = ::SoraeTournaments::Tournament.where(pond_id: profile.pond_id, owner_id: profile.pond.owner_id, deleted_at: nil).find(event_id)
      t.with_lock do
        allowed_status = t.live? ? %w[open running] : %w[closed running]
        require!(t.deleted_at.nil? && t.pond_id == profile.pond_id && allowed_status.include?(t.status) && Time.current < t.ends_at,
          "Chỉ liên kết chương trình chưa hết giờ của đúng hồ (giải đăng ký cần bốc thăm trước).")
        require!(visit.seat.between?(1, [t.capacity, profile.seat_count].min), "Ô không có trong cả sơ đồ hồ và giải đấu.")
        require!(!visit.tournament_links.exists?, "Lượt câu đã liên kết chương trình. Không tự sao chép sang giải khác.")
        check_competition_seat!(t, visit.seat, preserve: true)
        row = nil
        if t.live?
          row = t.seat_assignments.find_or_initialize_by(seat: visit.seat)
          owned_reservation = booking && booking.tournament_id == t.id && booking.seat == visit.seat && booking.status == "reserved"
          require!(!row.occupied? && (!row.reserved? || owned_reservation), "Ô giải đã có người/đặt trước. Không ghi đè dữ liệu cũ.")
          require!(!owned_reservation || row.reserved?, "Ô đặt giải đã thay đổi. Kiểm tra trước khi nhận khách.")
        else
          require!(t.drawn_at && t.approved.exists?(seat: visit.seat), "Ô này chưa có cần thủ được duyệt và bốc thăm.")
        end
        require!(visit.started_at <= t.ends_at && visit.ends_at > t.starts_at, "Ca câu không giao thời gian chương trình.")
        require!(!TournamentVisit.where(tournament_id: t.id,seat: visit.seat).where("released_at > ?",visit.started_at).exists?, "Giờ nhận mới không được trùng lượt đã trả ô.")
        require!(%w[base surcharge free].include?(fee_mode), "Chế độ phí giải không hợp lệ.")
        if fee_mode == "surcharge"
          visit.lines.create!(kind: "event_fee", name: "Phí giải: #{t.title}"[0,120], unit: "Lượt", unit_price: surcharge, quantity: 1)
        end
        if row
          row.update!(occupied: true, reserved: false, angler_label: visit.guest_name&.slice(0,50), checked_in_at: visit.started_at,
            checked_out_at: nil, session_starts_at: visit.started_at, session_ends_at: visit.ends_at, updated_by_id: actor.id,
            reservation_name: nil, reservation_at: nil, reservation_note: nil)
          t.update!(manual_count: [t.manual_count, t.seat_assignments.booked.count].max)
          log!(t, "check_in", visit.seat, actor, visit.started_at, visit.ends_at)
        end
        link = visit.tournament_links.create!(tournament_id: t.id, seat: visit.seat)
        if t.respond_to?(:entries) && defined?(::SoraeTournaments::Entry)
          begin
            ::SoraeTournaments::Entry.mark_received!(t, visit.seat, visit.guest_name, visit_id: visit.id)
          rescue ArgumentError => e
            raise RuleError, e.message
          end
        end
        link
      end
    end

    def self.with_link(visit)
      link = visit.tournament_links.find_by(released_at: nil)
      return unless link
      t = ::SoraeTournaments::Tournament.find(link.tournament_id)
      t.with_lock do
        row = t.live? ? t.seat_assignments.find_by!(seat: link.seat) : nil
        require!(!t.live? || row.occupied?, "Ô giải đã thay đổi. Kiểm tra trước khi tiếp tục.")
        yield(t, link, row)
      end
    end

    def self.edit_guest!(visit, actor)
      with_link(visit) do |t, link, row|
        row&.update!(angler_label: visit.guest_name&.slice(0,50), updated_by_id: actor.id)
      end
    end

    def self.extend!(visit, new_end, actor)
      with_link(visit) do |t, link, row|
        next unless row
        row.update!(session_ends_at: new_end, updated_by_id: actor.id)
        log!(t, "extend_session", link.seat, actor, visit.started_at, new_end)
      end
    end

    def self.move!(visit, number, actor)
      with_link(visit) do |t, link, row|
        require!(row && !t.competition?, "Không đổi ô trong lượt đã liên kết giải đấu.")
        require!(number <= t.capacity && !t.seat_assignments.booked.exists?(seat: number), "Ô đích giải đang bận.")
        target = t.seat_assignments.find_or_initialize_by(seat: number)
        target.update!(occupied: true, reserved: false, angler_label: visit.guest_name&.slice(0,50), checked_in_at: visit.started_at,
          checked_out_at: nil, session_starts_at: visit.started_at, session_ends_at: visit.ends_at, updated_by_id: actor.id)
        row.update!(occupied: false, checked_out_at: Time.current, session_starts_at: nil, session_ends_at: nil, angler_label: nil, updated_by_id: actor.id)
        log!(t, "move", link.seat, actor, visit.started_at, visit.ends_at, number)
        link.update!(seat: number)
      end
    end

    def self.release!(visit, actor)
      with_link(visit) do |t, link, row|
        now = Time.current
        if row
          row.update!(occupied: false, angler_label: nil, checked_out_at: now, session_starts_at: nil, session_ends_at: nil, updated_by_id: actor.id)
          log!(t, "check_out", link.seat, actor, visit.started_at, visit.ends_at)
        end
        link.update!(released_at: now)
      end
    end

    def self.log!(t, action, seat, actor, start_at, end_at, target = nil)
      t.seat_events.create!(action: action, seat: seat, target_seat: target, actor_id: actor.id,
        session_starts_at: start_at, session_ends_at: end_at)
    end
  end
end
