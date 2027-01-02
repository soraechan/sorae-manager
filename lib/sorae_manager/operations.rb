# frozen_string_literal: true

require "digest"
require "json"
require "date"
require "time"
require "securerandom"
require_relative "tournament_bridge"
require_relative "business_operations"
require_relative "business_report"
require_relative "extension_operations"

module ::SoraeManager
  class RuleError < StandardError; end
  class Conflict < RuleError; end

  class Operations
    include BusinessOperations
    include ExtensionOperations
    MIXED_COMPETITION_BATCH = true
    MAX_MONEY = 100_000_000
    ACTIONS = %w[configure save_category save_product save_plan save_customer
      book move_booking cancel_booking receive receive_competition_batch receive_seats_batch save_seat_locks extend edit_session edit_guest add_service add_services void_line move record_catch edit_catch void_catch
      checkout pay release link_tournament link_history cancel_visit add_expense void_expense save_program_finance add_income void_income
      rename_pond archive_pond restore_pond batch_release release_unpaid batch_pay close_day customer_debt_pay customer_debt_adjust
      save_fish_type fish_document fish_settlement book_calendar grant_visit_reward
      save_modules order_modules save_layout save_overview_mode save_quick_visibility save_fish_catalog save_fish_group delete_fish_group order_fish_group delete_fish_catalog save_plan_group delete_plan_group delete_plan order_plan ring_stock delete_reward_rule save_member remove_member inventory_type inventory_reconcile inventory_stock
      managed_catch resolve_fish void_managed_catch save_reward_rule claim_reward settle_reward void_reward quick_reward delete_customer save_dashboard].freeze

    def initialize(profile, actor, payload)
      @p = profile
      @actor = actor
      @data = payload
    end

    # Caller holds the profile row lock and wraps the command + audit in the same transaction.
    def execute!(operation)
      check!(ACTIONS.include?(operation), "Thao tác không hợp lệ.")
      check!(!@p.archived_at || operation == "restore_pond", "Hồ đã lưu trữ; khôi phục trước khi sửa.")
      ModulePolicy.check_command!(@p,operation,@data)
      ModulePolicy.check_staff!(@p,@actor,operation,@data)
      send(operation)
    end

    # Read-only preview using the exact server schedule and historical snapshot.
    def reward_options
      v = open_visit
      kind = str("kind",12,required:true)
      check!(%w[flip ring].include?(kind) && ModulePolicy.on?(@p,kind) && ModulePolicy.on?(@p,"catch"),"Chức năng chưa bật.")
      f = item(@p.fish_types.where(catalog_active:true),"fish_type_id")
      at = managed_time
      live = live_reward_source(v, f, kind)
      c = live ? v.catches.find_by(live_weighing_id:live.id,voided_at:nil) : optional_id("catch_id") && v.catches.where(voided_at:nil,live_weighing_id:nil).find(optional_id("catch_id"))
      check!(!c || c.fish_type_id==f.id || (c.fish_type_id.nil? && c.species.to_s.casecmp?(f.name)), "Cá không khớp loại.")
      m = c && @p.fish_movements.find_by(catch_id:c.id,kind:"catch")
      return [] if m && (m.outcome=="void" || (kind=="flip" && (%w[buy_trang buy_lake keep].include?(m.outcome) || @p.reward_claims.where(fish_movement_id:m.id,kind:"flip",voided_at:nil).exists?)))
      rules = if kind=="ring" && m && m.reward_snapshot.any? { |r| r["kind"]==kind }
        m.reward_snapshot.select { |r| r["kind"]==kind }
      else
        reward_snapshot(f.id,kind=="ring" && live ? (live.caught_at || live.weighed_at) : kind=="ring" && c ? (m&.occurred_at || c.occurred_at || c.created_at) : at,[kind])
      end
      rules.select do |r|
        cap = r["limit_count"]
        (!cap || @p.reward_claims.where(reward_rule_id:r["id"],voided_at:nil).sum(:quantity)<cap) && !(kind=="ring" && (r["track_stock"] || live) && m && @p.reward_claims.where(fish_movement_id:m.id,reward_rule_id:r["id"],voided_at:nil).exists?)
      end
    end

    private

    def live_reward_source(v, f, kind)
      link = v.tournament_links.find_by(released_at:nil)
      id = optional_id("live_weighing_id")
      if !link
        check!(!id, "Cá không thuộc lượt đang liên kết giải.")
        return nil
      end
      check!(ModulePolicy.owner?(@p,@actor), "Chỉ chủ hồ được ghi thưởng cá của giải.")
      check!(id && @data["catch_id"].blank? && TournamentBridge.full_supported?, "Chọn cá đã báo trong giải; không tạo cá lần hai.")
      t = TournamentBridge.event_scope(@p).find(link.tournament_id)
      fish = t.weighings.valid_records.where(manager_visit_id:v.id,seat:link.seat).find_by(id:id)
      check!(fish && fish.species.to_s.strip.casecmp?(f.name.to_s.strip), "Cá không thuộc lượt hoặc không khớp loại. Kiểm tra nhật ký giải.")
      check!(kind!="ring" || !fish.confirmed_window?, "Cá chưa có giờ lên chính xác. Xác minh giờ tại nhật ký trước khi xét khuyên.")
      fish
    end

    def check!(condition, message)
      raise RuleError, message unless condition
    end

    def str(key, max, required: false)
      raw = @data[key]
      check!(raw.nil? || raw.is_a?(String), "Dữ liệu #{key} không hợp lệ.")
      value = raw.to_s.strip
      check!(value.length <= max && (!required || value.present?), "Vui lòng kiểm tra #{key} (tối đa #{max} ký tự).")
      value.presence
    end

    def int(key, min, max)
      raw = @data[key]
      check!((raw.is_a?(String) || raw.is_a?(Integer)) && /\A\d{1,15}\z/.match?(raw.to_s), "#{key}: nhập số nguyên hợp lệ.")
      n = raw.to_i
      check!(n.between?(min, max), "#{key}: giá trị phải từ #{min} đến #{max}.")
      n
    end

    def bool(key)
      check!([true, false].include?(@data[key]), "#{key}: trạng thái không hợp lệ.")
      @data[key]
    end

    def optional_id(key)
      return nil if @data[key].blank?
      int(key, 1, 9_000_000_000_000_000)
    end

    def item(scope, key)
      scope.find(int(key, 1, 9_000_000_000_000_000))
    end

    def find_or_new(scope)
      id = optional_id("id")
      id ? scope.find(id) : scope.new
    end

    def unique_name!(scope, record, name)
      scope = scope.where.not(id: record.id) if record.persisted?
      check!(!scope.where("lower(name) = lower(?)", name).exists?, "Tên này đã tồn tại trong danh sách.")
    end

    def customer
      id = optional_id("customer_id")
      id ? @p.customers.where(active: true).find(id) : nil
    end

    def seat(key = "seat")
      int(key, 1, @p.seat_count)
    end

    def open_visit
      item(@p.visits.where(status: "open"), "visit_id")
    end

    def globally_locked!(number)
      check!(!Array(@p.module_settings["locked_seats"]).include?(number), "Ô #{number} đang khóa.")
    end

    def save_seat_locks
      check!(ModulePolicy.owner?(@p,@actor), "Chỉ chủ hồ được khóa ô.")
      single = @data["unlock"] == true
      seat = @data["seat"]
      check!(!single || (seat.is_a?(Integer) && seat.between?(1,@p.seat_count)), "Ô không hợp lệ.")
      seats = @data["seats"]
      check!(single || (seats.is_a?(Array) && seats.all? { |n| n.is_a?(Integer) && n.between?(1,@p.seat_count) } && seats.uniq == seats), "Danh sách ô không hợp lệ.")
      event_id = optional_id("tournament_id")
      if event_id
        t = TournamentBridge.event_scope(@p).where(manager_managed:true,deleted_at:nil).find(event_id)
        return t.with_lock do
          check!(t.live? && t.competition? && %w[open running].include?(t.status), "Giải không cho đổi ô khóa.")
          seats = Array(t.excluded_seats) - [seat] if single
          check!(seats.all? { |n| n <= t.capacity } && seats.size < t.capacity, "Số ô không hợp lệ.")
          added = seats - Array(t.excluded_seats)
          check!(!t.seat_assignments.booked.where(seat:added).exists? && !t.seat_events.where(seat:added).exists? && !t.weighings.where(seat:added).exists? && !t.entries.where(seat:added).exists?, "Ô đã có dữ liệu thi đấu.")
          check!(!@p.bookings.where(tournament_id:t.id,status:"reserved",seat:added).exists?, "Ô đã có lịch giải.")
          check!(t.entries.count <= t.capacity-seats.size && t.manual_count <= t.capacity-seats.size, "Không đủ ô thi đấu.")
          before = t.excluded_seats
          t.update!(excluded_seats:seats.sort)
          {tournament_id:t.id,before:before,seats:seats.sort}
        end
      end
      before = Array(@p.module_settings["locked_seats"])
      seats = before - [seat] if single
      added = seats-before
      check!(!@p.visits.where(status:"open",seat:added).exists? && !@p.bookings.where(status:"reserved",seat:added).exists?, "Ô đang có khách hoặc đặt trước.")
      @p.update!(module_settings:@p.module_settings.merge("locked_seats"=>seats.sort))
      {before:before,seats:seats.sort}
    end

    # All selected seats succeed or roll back together under the profile transaction.
    def receive_seats_batch
      check!(ModulePolicy.owner?(@p,@actor), "Chỉ chủ hồ được nhận ô hàng loạt.")
      seats = @data["seats"]
      check!(seats.is_a?(Array) && seats.size.between?(1,@p.seat_count) && seats.all? { |n| n.is_a?(Integer) && n.between?(1,@p.seat_count) } && seats.uniq == seats, "Chọn các ô khác nhau.")
      plan = item(@p.plans.where(active:true),"plan_id")
      start = str("started_at",32,required:true)
      event_id = optional_id("tournament_id")
      names = @data.fetch("guest_names", {})
      check!(names.is_a?(Hash) && names.keys.all? { |key| seats.map(&:to_s).include?(key) } &&
        names.values.all? { |name| name.is_a?(String) && name.length <= 120 }, "Tên cần thủ hoặc ô không hợp lệ.")
      check!(!@data.key?("receive_mode") || @data["receive_mode"] == (event_id ? "competition" : "ordinary"), "Chế độ nhận ô không khớp giải đấu.")
      task = lambda do
        seats.sort.map do |n|
          Operations.new(@p,@actor,{"seat"=>n,"plan_id"=>plan.id,"started_at"=>start,"tournament_id"=>event_id,"guest_name"=>names[n.to_s],"paid_now"=>false,"fee_mode"=>"base"}).execute!("receive")
        end
      end
      results = if event_id
        check!(TournamentBridge.supported? && ModulePolicy.on?(@p,"live"), "Liên kết giải chưa bật.")
        event = TournamentBridge.event_scope(@p).where(manager_managed:true,deleted_at:nil).find(event_id)
        event.with_lock do
          check!(event.live? && %w[open running].include?(event.status), "Chương trình không nhận ô.")
          task.call
        end
      else
        task.call
      end
      {seats:seats,visits:results,tournament_id:event_id}
    end

    def free_seat!(number, allow_booking: false)
      globally_locked!(number)
      check!(!@p.visits.where(seat: number, status: "open").exists?, "Ô đã có khách.")
      check!(allow_booking || !@p.bookings.where(seat: number, status: "reserved", ends_at: nil).exists?, "Ô đã đặt trước.")
    end

    def configure
      count = int("seat_count", 1, 500)
      check!(!@p.visits.where(status: "open").where("seat > ?", count).exists? &&
        !@p.bookings.where(status: "reserved").where("seat > ?", count).exists?, "Không thể giảm số ô khi vẫn có khách hoặc đặt chỗ ở ô bị bỏ.")
      TournamentBridge.check_capacity!(@p, count)
      rename_pond if @data.key?("name") || @data.key?("address")
      @p.update!(seat_count: count, warning_minutes: int("warning_minutes", 1, 180), module_settings: @p.module_settings.merge("locked_seats"=>Array(@p.module_settings["locked_seats"]).select { |n| n <= count }))
      { profile_id: @p.id }
    end

    def save_category
      r = find_or_new(@p.categories)
      name = str("name", 80, required: true)
      unique_name!(@p.categories, r, name)
      check!(r.persisted? || @p.categories.count < 100, "Tối đa 100 nhóm dịch vụ mỗi hồ.")
      before = r.persisted? ? r.slice(:name, :active) : nil
      r.update!(name: name, active: bool("active"))
      { category_id: r.id, before: before, after: r.slice(:name, :active) }
    end

    def save_product
      r = find_or_new(@p.products)
      category = item(@p.categories, "category_id")
      name = str("name", 120, required: true)
      unique_name!(@p.products.where(category_id: category.id), r, name)
      check!(r.persisted? || @p.products.count < 2000, "Tối đa 2.000 dịch vụ mỗi hồ.")
      before = r.persisted? ? r.slice(:name, :category_id, :unit, :price, :active) : nil
      r.update!(category: category, name: name, unit: str("unit", 40, required: true),
        price: int("price", 0, MAX_MONEY), active: bool("active"))
      { product_id: r.id, before: before, after: r.slice(:name, :category_id, :unit, :price, :active) }
    end

    def save_plan
      r = find_or_new(@p.plans)
      name = str("name", 100, required: true)
      unique_name!(@p.plans, r, name)
      check!(r.persisted? || @p.plans.count < 100, "Tối đa 100 loại ca câu.")
      before = r.persisted? ? r.slice(:name, :minutes, :price, :active) : nil
      r.update!(name: name, minutes: int("minutes", 1, 1440), price: int("price", 0, MAX_MONEY), active: bool("active"))
      if @data.key?("group_id")
        group = str("group_id", 40)
        config = @p.module_settings.deep_dup
        check!(group.nil? || Array(config["plan_groups"]).any? { |g| g["id"] == group }, "Nhóm ca không hợp lệ.")
        config["plan_groups_by_id"] ||= {}
        config["plan_groups_by_id"][r.id.to_s] = group
        @p.update!(module_settings: config)
      end
      { plan_id: r.id, before: before, after: r.slice(:name, :minutes, :price, :active) }
    end

    def save_customer
      r = find_or_new(@p.customers)
      check!(r.persisted? || @p.customers.count < 10_000, "Tối đa 10.000 khách quen.")
      if @data["active"] == false && r.persisted?
        check_customer_removable!(r)
      end
      r.update!(name: str("name", 120, required: true), phone: str("phone", 40), tier: str("tier", 60),
        note: str("note", 1000), active: bool("active"))
      if @data["remove_avatar"] == true
        r.update!(avatar_id: nil)
      end
      { customer_id: r.id }
    end

    def check_customer_removable!(r)
      check!(!@p.visits.where(customer_id:r.id,status:"open").exists? && !@p.bookings.where(customer_id:r.id,status:"reserved").exists? && BusinessReport.debt_totals(@p).fetch(r.id,0).zero?, "Khách còn nợ, đang câu hoặc có lịch đặt.")
    end

    def delete_customer
      r = item(@p.customers,"customer_id")
      check_customer_removable!(r)
      history = [@p.visits,@p.bookings,@p.manual_debts,@p.fish_documents].any? { |scope| scope.where(customer_id:r.id).exists? }
      if history
        r.update!(active:false)
      else
        r.destroy!
      end
      { customer_id:r.id, archived:history }
    end

    def save_dashboard
      keys = %w[operations finance fish alerts]
      order = @data["order"]
      hidden = @data["hidden"]
      check!(order.is_a?(Array) && order.sort == keys.sort && hidden.is_a?(Array) && (hidden-keys).empty?, "Thiết lập tổng quan không hợp lệ.")
      @p.update!(module_settings:@p.module_settings.merge("dashboard_order"=>order,"dashboard_hidden"=>hidden.uniq))
      {order:order,hidden:hidden}
    end

    def local_time(key)
      value = str(key, 16, required: true)
      check!(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}\z/.match?(value), "Ngày giờ không hợp lệ.")
      y, m, d, h, min = value.scan(/\d+/).map(&:to_i)
      check!(Date.valid_date?(y,m,d) && h.between?(0,23) && min.between?(0,59), "Ngày giờ không hợp lệ.")
      Time.new(y,m,d,h,min,0,"+07:00")
    end

    def book
      n = seat
      free_seat!(n)
      check!(!@p.bookings.where(seat: n,status: "reserved").exists?, "Ô có lịch đặt trước.")
      arrival = local_time("arrival_at")
      check!(arrival >= 5.minutes.ago && arrival <= 90.days.from_now, "Giờ đặt ô phải trong 90 ngày tới.")
      c = customer
      label = c&.name || str("guest_name", 120)
      check!(label.present?, "Nhập tên hoặc chọn khách quen để giữ ô.")
      r = @p.bookings.create!(seat: n, customer: c, guest_name: label, arrival_at: arrival, note: str("note", 500), tournament_id: optional_id("tournament_id"))
      TournamentBridge.book!(@p, r, @actor)
      { booking_id: r.id, seat: n }
    end

    def calendar_conflict!(number, start_at, end_at, except: nil)
      scope = @p.bookings.where(seat: number,status: "reserved")
      scope = scope.where.not(id: except) if except
      check!(!scope.where("ends_at IS NULL OR (arrival_at < ? AND ends_at > ?)",end_at,start_at).exists?, "Trùng lịch đặt ô.")
    end

    def book_calendar
      n = seat
      globally_locked!(n)
      arrival = local_time("arrival_at")
      plan = item(@p.plans.where(active: true),"plan_id")
      ending = @data["ends_at"].present? ? local_time("ends_at") : arrival + plan.minutes.minutes
      check!(arrival >= 5.minutes.ago && arrival <= 90.days.from_now && ending > arrival && ending-arrival <= 7.days,"Khoảng giờ đặt không hợp lệ.")
      calendar_conflict!(n,arrival,ending)
      check!(!@p.visits.where(seat: n,status: "open").where("started_at < ? AND ends_at > ?",ending,arrival).exists?, "Ô đang có ca câu trùng lịch.")
      c = customer
      deposit = @data["deposit_amount"].present? ? int("deposit_amount",0,plan.price) : 0
      method = cash_method
      r = @p.bookings.create!(seat: n,customer: c,guest_name: c&.name || str("guest_name",120) || "Khách lẻ",
        guest_phone: str("guest_phone",40) || c&.phone,arrival_at: arrival,ends_at: ending,plan_id: plan.id,
        deposit_amount: deposit,deposit_method: method,tournament_id: optional_id("tournament_id"),note: str("note",500))
      TournamentBridge.book!(@p,r,@actor)
      business_cash!("in",deposit,"Đặt cọc ô #{n} ##{r.id}",ledger_reference("deposit",r.id),method,tournament_id: r.tournament_id) if deposit.positive?
      { booking_id: r.id, seat: n, arrival_at: arrival.iso8601, ends_at: ending.iso8601, deposit: deposit }
    end

    def move_booking
      r = item(@p.bookings.where(status: "reserved"), "booking_id")
      target = seat
      globally_locked!(target)
      if r.ends_at
        calendar_conflict!(target,r.arrival_at,r.ends_at,except: r.id)
        check!(!@p.visits.where(seat: target,status: "open").where("started_at < ? AND ends_at > ?",r.ends_at,r.arrival_at).exists?,"Ô đang có ca câu trùng lịch.")
      else
        free_seat!(target)
        check!(!@p.bookings.where(seat: target,status: "reserved").exists?, "Ô có lịch đặt trước.")
      end
      TournamentBridge.move_booking!(@p, r, target, @actor)
      old = r.seat
      r.update!(seat: target)
      { booking_id: r.id, from: old, to: target }
    end

    def cancel_booking
      r = item(@p.bookings.where(status: "reserved"), "booking_id")
      TournamentBridge.cancel_booking!(@p, r, @actor)
      reason = str("reason",250,required: true)
      if r.deposit_amount.positive?
        check!(@data["refund_deposit"] == true, "Xác nhận đã hoàn tiền cọc trước khi hủy.")
        business_cash!("out",r.deposit_amount,"Hoàn cọc ô #{r.seat} ##{r.id}",ledger_reference("deposit_refund",r.id),r.deposit_method || "other",reason,tournament_id: r.tournament_id)
      end
      r.update!(status: "cancelled")
      { booking_id: r.id, seat: r.seat, reason: reason, refunded: r.deposit_amount }
    end

    def add_plan!(visit, plan)
      visit.lines.create!(kind: "fishing", name: plan.name, unit: "Ca", unit_price: plan.price,
        quantity: 1, source_id: plan.id, minutes: plan.minutes)
    end

    # Profile lock is held by command; acquire the event lock in the same order as receive.
    def receive_competition_batch
      raise Discourse::InvalidAccess unless ModulePolicy.owner?(@p, @actor)
      check!(TournamentBridge.supported? && ModulePolicy.on?(@p, "live"), "Liên kết giải chưa bật.")
      event = TournamentBridge.event_scope(@p).find(optional_id("tournament_id"))
      specs = @data["entries"]
      if specs
        check!(specs.is_a?(Array) && specs.size.between?(1,25) && specs.all? { |r| r.is_a?(Hash) && r["id"].is_a?(Integer) && r["id"].positive? && r["plan_id"].is_a?(Integer) && r["plan_id"].positive? && (r["name"].nil? || r["name"].is_a?(String) && r["name"].length <= 120) && r["started_at"].is_a?(String) }, "Chọn tối đa 25 suất, gói ca và giờ vào hợp lệ.")
        ids = specs.map { |r| r["id"] }
      else
        plan = item(@p.plans.where(active: true), "plan_id")
        ids = @data["entry_ids"]
      end
      check!(ids.is_a?(Array) && ids.size.between?(1, 25) && ids.all? { |id| id.is_a?(Integer) && id.positive? } && ids.uniq == ids, "Chọn tối đa 25 suất khác nhau.")
      event.with_lock do
        check!(event.deleted_at.nil? && event.manager_managed? && event.live? && event.competition? && event.respond_to?(:entries) && %w[open running].include?(event.status), "Giải không cho nhận ô.")
        entries = event.entries.where(id: ids, received_at: nil).where.not(seat: nil).order(:seat).to_a
        check!(entries.size == ids.size, "Danh sách vừa thay đổi. Tải lại rồi kiểm tra.")
        results = entries.map do |entry|
          spec = specs&.find { |r| r["id"] == entry.id }
          selected_plan = spec ? @p.plans.where(active: true).find(spec["plan_id"]) : plan
          payload = { "seat" => entry.seat, "plan_id" => selected_plan.id, "tournament_id" => event.id,
            "guest_name" => spec&.dig("name").to_s.strip.presence || entry.name, "guest_phone" => entry.phone.to_s, "fee_mode" => "preset", "paid_now" => false }
          payload["started_at"] = spec["started_at"] if spec
          Operations.new(@p, @actor, payload).execute!("receive")
        end
        { tournament_id: event.id, entry_ids: ids, visits: results }
      end
    end

    def receive
      n = seat
      expected_booking = optional_id("booking_id")
      booking = expected_booking ? @p.bookings.where(seat: n,status: "reserved").find(expected_booking) : @p.bookings.find_by(seat: n,status: "reserved",ends_at: nil)
      check!(booking&.id == expected_booking, "Trạng thái đặt ô đã thay đổi. Tải lại dữ liệu.")
      free_seat!(n, allow_booking: booking.present?)
      plan = item(@p.plans.where(active: true), "plan_id")
      c = booking ? booking.customer : customer
      label = booking ? booking.guest_name : (str("guest_name", 120) || c&.name)
      now = Time.current
      start_at = @data["started_at"].present? ? local_time("started_at") : now
      event_id = optional_id("tournament_id") || booking&.tournament_id
      check!(!@data.key?("receive_mode") || @data["receive_mode"] == (event_id ? "competition" : "ordinary"), "Chế độ nhận ô không khớp giải đấu.")
      if event_id
        last_release = TournamentVisit.where(tournament_id: event_id, seat: n, visit_id: @p.visits.select(:id)).maximum(:released_at)
        if last_release && start_at < last_release && start_at.to_i / 60 == last_release.to_i / 60
          start_at = last_release
        end
      end
      end_at = @data["ends_at"].present? ? local_time("ends_at") : start_at + plan.minutes.minutes
      check!(start_at <= now + 60 && end_at > start_at && end_at - start_at <= 7.days, "Giờ nhận/kết thúc không hợp lệ.")
      calendar_conflict!(n,start_at,end_at,except: booking&.id)
      if booking&.ends_at
        check!(start_at >= booking.arrival_at - 1.hour && start_at < booking.ends_at, "Chỉ nhận ô gần giờ đặt; kiểm tra ngày giờ.")
      end
      phone = booking&.guest_phone || (@data.key?("guest_phone") ? str("guest_phone", 40).to_s : c&.phone)
      if event_id && TournamentBridge.supported?
        event = TournamentBridge.event_scope(@p).find(event_id)
        if event.respond_to?(:entries)
          entry = event.entries.find_by(seat: n, received_at: nil)
          if entry && !c && !booking
            label = entry.name if label.blank?
            phone = entry.phone if phone.blank?
          end
        end
      end
      if @data["save_as_customer"] == true && !c
        check!(ModulePolicy.on?(@p, "customers") && (ModulePolicy.owner?(@p, @actor) || ModulePolicy.permissions(@p, @actor).include?("save_customer")), "Không có quyền lưu khách quen.")
        check!(label.present?, "Nhập tên khách để lưu vào danh sách.")
        normalized = phone.to_s.gsub(/\D/, "").sub(/\A(?:0084|84)(?=\d{9}\z)/, "0")
        matches = normalized.present? ? @p.customers.where("regexp_replace(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g'), '^(0084|84)([0-9]{9})$', '0\\2') = ?", normalized).to_a : []
        check!(matches.size <= 1 && matches.none? { |r| !r.active }, "SĐT trùng hoặc khách đã lưu trữ. Chọn khách quen có sẵn.")
        c = matches.first
        unless c
          check!(@p.customers.count < 10_000, "Tối đa 10.000 khách quen.")
          c = @p.customers.create!(name: label, phone: phone, active: true)
        end
        label = c.name
        phone = c.phone
      end
      visit = @p.visits.create!(seat: n, initial_seat: n, customer: c, guest_name: label, guest_phone: phone,
        started_at: start_at, ends_at: end_at, note: str("note", 500))
      add_plan!(visit, plan)
      check!(!booking&.tournament_id || event_id == booking.tournament_id, "Ô đặt giải phải nhận đúng chương trình.")
      check!(@data["fee_mode"] != "surcharge" || event_id, "Chọn chương trình trước khi thêm phí giải.")
      if event_id
        mode, surcharge = event_fee(event_id)
        TournamentBridge.link!(@p, visit, event_id, @actor, fee_mode: mode, surcharge: surcharge, booking: booking)
      end
      if booking && booking.deposit_amount.positive?
        check!(booking.deposit_amount <= visit.balance,"Tiền cọc vượt giá trị ca; chọn ca phù hợp trước khi nhận.")
        visit.update!(deposit_credit: booking.deposit_amount)
      end
      old_debt = @data["old_debt_amount"].present? ? int("old_debt_amount",0, BusinessOperations::MAX_DOC) : 0
      old_debt_rows = []
      if old_debt.positive?
        check!(c.present?, "Chọn khách quen trước khi thu nợ.")
        method = @data["payment_method"]
        begin
          @data["payment_method"] = @data["old_debt_method"]
          old_debt_rows = reduce_customer_debt!(c,old_debt)
        ensure
          @data["payment_method"] = method
        end
      end
      if @data["paid_now"] == true && visit.balance > 0
        collect!(visit, visit.balance)
      end
      booking&.update!(status: "checked_in", checked_in_visit_id: visit.id)
      { visit_id: visit.id, seat: n, tournament_id: event_id, plan_id: plan.id, price: plan.price, prior_debt_received: old_debt, customer_id: c&.id, debt_allocations: old_debt_rows }
    end

    def extend
      v = open_visit
      plan = item(@p.plans.where(active: true), "plan_id")
      # A late extension begins at the earlier scheduled end only if still within that extension.
      new_end = v.ends_at + plan.minutes.minutes
      check!(new_end > Time.current, "Ca nối vẫn đã hết giờ. Chọn ca dài hơn hoặc trả ô và nhận ca mới.")
      check!(new_end <= v.started_at + 7.days, "Một lượt câu không dài quá 7 ngày.")
      calendar_conflict!(v.seat,v.ends_at,new_end)
      add_plan!(v, plan)
      TournamentBridge.extend!(v, new_end, @actor)
      v.update!(ends_at: new_end)
      { visit_id: v.id, plan_id: plan.id, price: plan.price, ends_at: new_end.iso8601 }
    end

    def edit_session
      v = open_visit
      start_at, end_at = local_time("started_at"), local_time("ends_at")
      check!(start_at <= Time.current + 60 && end_at > start_at && end_at - start_at <= 7.days, "Giờ nhận/kết thúc không hợp lệ.")
      calendar_conflict!(v.seat,start_at,end_at)
      # Billing follows the selected plan, not clock correction.
      TournamentBridge.edit_session!(v, start_at, end_at, @actor)
      before = v.slice(:started_at,:ends_at)
      reason = str("reason", 250, required: true)
      v.update!(started_at: start_at, ends_at: end_at)
      { visit_id: v.id, before: before, after: v.slice(:started_at,:ends_at), reason: reason }
    end

    # Update the visit snapshot, not the customer's reusable address book.
    def edit_guest
      v = open_visit
      c = customer
      check!(v.customer_id == c&.id || @data["confirm_customer_change"] == true, "Xác nhận đổi liên kết khách hàng.")
      label = str("guest_name", 120)
      phone = str("guest_phone", 40).to_s
      before = v.slice(:guest_name, :customer_id)
      v.update!(guest_name: label, guest_phone: phone, customer: c)
      TournamentBridge.edit_guest!(v, @actor)
      { visit_id: v.id, before: before, after: v.slice(:guest_name, :customer_id) }
    end

    # One command, profile lock, one idempotency key; invalid item rolls back all.
    def add_services
      v = open_visit
      rows = @data["items"]
      check!(rows.is_a?(Array) && rows.length.between?(1, 100) && rows.all? { |r| r.is_a?(Hash) }, "Chọn từ 1 đến 100 sản phẩm.")
      check!(rows.map { |r| r["product_id"].to_s }.uniq.length == rows.length, "Sản phẩm bị trùng.")
      check!(v.lines.count + rows.length <= 2000, "Hóa đơn đã đạt giới hạn dòng.")
      original = @data
      result = rows.map do |r|
        @data = { "visit_id" => v.id, "product_id" => r["product_id"], "quantity" => r["quantity"] }
        add_service
      end
      { visit_id: v.id, lines: result }
    ensure
      @data = original if original
    end

    def add_service
      v = open_visit
      product = item(@p.products.where(active: true), "product_id")
      check!(product.category.active?, "Nhóm dịch vụ đã ngừng bán.")
      quantity = int("quantity", 1, 1000)
      check!(v.lines.count < 2000, "Hóa đơn đã đạt giới hạn dòng.")
      row = v.lines.create!(kind: "service", name: product.name, category_name: product.category.name,
        unit: product.unit, unit_price: product.price, quantity: quantity, source_id: product.id)
      { visit_id: v.id, line_id: row.id, quantity: quantity, unit_price: row.unit_price }
    end

    def void_line
      v = open_visit
      row = item(v.active_lines.where(kind: "service"), "line_id")
      reason = str("reason", 250, required: true)
      check!(v.balance >= row.unit_price * row.quantity, "Không thể hủy dòng đã thu. Cần xử lý hoàn tiền trước.")
      row.update!(voided_at: Time.current, voided_by_id: @actor.id, void_reason: reason)
      { visit_id: v.id, line_id: row.id, reason: reason }
    end

    def move
      v = open_visit
      n = seat
      free_seat!(n)
      calendar_conflict!(n,Time.current,[v.ends_at,Time.current+1.minute].max)
      from = v.seat
      TournamentBridge.move!(v, n, @actor)
      v.update!(seat: n)
      { visit_id: v.id, from: from, to: n }
    end

    def record_catch
      v = open_visit
      check!(!v.tournament_links.where(released_at: nil).exists?, "Lượt đang liên kết giải: dùng Báo / cân cá trong Giải đấu để tính giải một lần.")
      type_id = optional_id("fish_type_id")
      f = type_id && @p.fish_types.where(catalog_active: true).find(type_id)
      if f && ModulePolicy.on?(@p,"inventory") && f.inventory_ready?
        ModulePolicy.check_staff!(@p,@actor,"managed_catch",@data)
        @data["outcome"] ||= "pending"
        return managed_catch
      end
      qty = int("quantity", 1, 1000)
      grams = @data["grams"].blank? ? nil : int("grams", 1, 1_000_000)
      check!(grams.nil? || qty == 1, "Cân từng con hoặc báo số lượng không cân.")
      check!(v.catches.count < 2000, "Đã đạt giới hạn báo cá cho lượt này.")
      r = v.catches.create!(quantity: qty, grams: grams, species: f ? f.name : str("species", 80), fish_type_id: f&.id, occurred_at: managed_time, reported_seat: v.seat, reported_guest: v.guest_name, note: str("note", 500))
      { visit_id: v.id, catch_id: r.id, quantity: qty, grams: grams }
    end

    # Correct the canonical report, not a second catch. Resolve historical seats
    # using immutable visit IDs and actual move events, not today's occupant.
    def edit_catch
      c = Catch.where(visit_id:@p.visits.where.not(status:"cancelled").select(:id),voided_at:nil).find(int("catch_id",1,9_000_000_000_000_000))
      original = c.visit
      check!(!original.tournament_links.exists?, "Cá có liên kết giải; sửa tại nhật ký giải.")
      at = managed_time
      old_at = c.occurred_at || c.created_at
      at = old_at if at.to_i/60 == old_at.to_i/60
      n = seat
      reason = str("reason",250,required:true)
      unchanged_location = n==(c.reported_seat || original.seat) && at==old_at
      candidates = unchanged_location ? [original] : @p.visits.where.not(status:"cancelled").where("started_at <= ? AND (closed_at IS NULL OR closed_at >= ?)",at,at).to_a.select do |v|
        move = @p.events.where(operation:"move").where("details @> ?::jsonb",{visit_id:v.id}.to_json).where("created_at <= ?",at).order(created_at: :desc,id: :desc).first
        (move ? move.details["to"] : v.initial_seat || v.seat).to_i == n
      end
      # Unchanged legacy location stays bound to its original visit.
      check!(candidates.length==1, "Không xác định duy nhất lượt câu tại ô và giờ này. Kiểm tra ngày/giờ.")
      v = candidates.first
      check!(!v.tournament_links.exists?, "Không chuyển báo cá vào lượt có liên kết giải.")
      id = optional_id("fish_type_id")
      f = id && @p.fish_types.find(id)
      check!(!f || f.catalog_active? || f.id==c.fish_type_id,"Loại cá đã ngừng dùng.")
      qty = int("quantity",1,1000)
      grams = @data["grams"].blank? ? nil : int("grams",1,1_000_000)
      m = @p.fish_movements.find_by(catch_id:c.id,kind:"catch")
      check!(grams.nil? || qty==1 || (m && f&.tracking_unit=="head"),"Cân từng con hoặc báo số lượng không cân.")
      same = v.id==original.id && n==(c.reported_seat || original.seat) && at.to_i/60==(c.occurred_at || c.created_at).to_i/60 && id==c.fish_type_id && qty==c.quantity && grams==(m&.weight_grams || c.grams) && (f ? f.name : str("species",80))==c.species
      if m
        safe = %w[pending reported release].include?(m.outcome) && m.lake_delta.zero? && m.trang_delta.zero? && !@p.fish_movements.where(kind:%w[resolve void_catch],source_id:m.id).exists? && !@p.reward_claims.where(fish_movement_id:m.id).exists?
        check!(same || (safe && f && (m.outcome=="reported" || f.inventory_ready?)), "Cá đã liên kết tồn / thưởng hoặc đã xử lý. Chỉ sửa ghi chú; điều chỉnh nghiệp vụ liên quan trước.")
        if !same && f.inventory_ready?
          baseline = @p.fish_movements.where(fish_type_id:f.id,kind:"reconcile").minimum(:occurred_at)
          check!(!baseline || at>=baseline.change(sec:0), "Giờ sửa trước tồn đầu kỳ.")
        end
      elsif f && ModulePolicy.on?(@p,"inventory") && f.inventory_ready? && !same
        check!(false,"Loại cá đang theo dõi tồn: dùng nghiệp vụ quản lý cá để tránh thiếu biến động tồn.")
      end
      fields = %w[visit_id reported_seat reported_guest fish_type_id species quantity grams occurred_at note]
      before = c.attributes.slice(*fields)
      movement_before = m&.attributes&.slice("fish_type_id","visit_id","unit","units","weight_grams","occurred_at","outcome")
      c.update!(visit_id:v.id,reported_seat:n,reported_guest:v.guest_name,fish_type_id:id,species:f ? f.name : str("species",80),quantity:qty,grams:qty==1 ? grams : nil,occurred_at:at,note:str("note",500))
      if m
        updates = {note:c.note}
        unless same
          unit = f.tracking_unit || "gram"
          updates.merge!(fish_type_id:f.id,visit_id:v.id,occurred_at:at,unit:unit,units:unit=="head" ? qty : grams,weight_grams:grams,outcome:m.outcome=="reported" && f.inventory_ready? ? "pending" : m.outcome,reward_snapshot:reward_snapshot(f.id,at,["ring"]))
        end
        m.update!(updates)
      end
      {visit_id:v.id,previous_visit_id:original.id,catch_id:c.id,seat:n,guest:v.guest_name,reason:reason,before:before,after:c.attributes.slice(*fields),movement_before:movement_before,movement_after:m&.attributes&.slice("fish_type_id","visit_id","unit","units","weight_grams","occurred_at","outcome")}
    end

    def void_catch
      v = open_visit
      r = item(v.catches.where(voided_at: nil), "catch_id")
      check!(!@p.fish_movements.where(catch_id: r.id).exists?, "Hủy tại nhật ký quản lý cá để cập nhật tồn.")
      reason = str("reason", 250, required: true)
      r.update!(voided_at: Time.current)
      { visit_id: v.id, catch_id: r.id, reason: reason }
    end

    def link_tournament
      v = open_visit
      event_id = int("tournament_id", 1, 9_000_000_000_000_000)
      mode, surcharge = event_fee(event_id)
      link = TournamentBridge.link!(@p, v, event_id, @actor, fee_mode: mode, surcharge: surcharge)
      { visit_id: v.id, tournament_id: link.tournament_id }
    end

    def link_history
      check!(@data["confirm_history"] == true, "Xác nhận lượt đã tham gia thực tế.")
      v = item(@p.visits.where(status: %w[paid released]), "visit_id")
      TournamentBridge.link_history!(@p, v, int("tournament_id", 1, 9_000_000_000_000_000), @actor)
    end

    def collect!(v, amount)
      check!(amount.positive? && amount <= v.balance, "Số tiền phải lớn hơn 0 và không vượt dư nợ.")
      method = str("payment_method", 20, required: true)
      check!(%w[cash transfer other].include?(method), "Hình thức thanh toán không hợp lệ.")
      note = str("note", 500)
      v.payments.create!(amount: amount, payment_method: method, note: note, paid_at: Time.current, actor_id: @actor.id)
      v.update!(paid_amount: v.paid_amount + amount, payment_method: method, payment_note: note)
    end

    def pay
      v = item(@p.visits.where(status: %w[open released]), "visit_id")
      amount = int("amount", 1, 200_000_000_000_000)
      before = v.balance
      collect!(v, amount)
      v.update!(status: "paid") if v.status == "released" && v.balance.zero?
      { visit_id: v.id, amount: amount, before: before, balance: v.balance, after: v.balance }
    end

    # Same collection and closing primitives as the existing single-visit commands.
    # All rows are validated under the controller's profile lock before any writes.
    def batch_pay
      items = @data["items"]
      check!(items.is_a?(Array) && items.length.between?(1, 50), "Chọn từ 1 đến 50 hóa đơn.")
      valid_number = ->(n) { (n.is_a?(Integer) || n.is_a?(String)) && /\A\d{1,15}\z/.match?(n.to_s) }
      check!(items.all? { |r| r.is_a?(Hash) && %w[visit_id amount expected_balance].all? { |k| valid_number.call(r[k]) } }, "Danh sách thu không hợp lệ.")
      ids = items.map { |r| r["visit_id"].to_i }
      check!(ids.uniq.length == ids.length && ids.all?(&:positive?), "Hóa đơn bị trùng hoặc không hợp lệ.")
      rows = @p.visits.where(status: %w[open released], id: ids).order(:id).index_by(&:id)
      check!(rows.size == ids.size, "Có hóa đơn đã thay đổi hoặc không thuộc hồ.")
      allocations = items.map do |r|
        v = rows.fetch(r["visit_id"].to_i)
        amount = r["amount"].to_i
        balance = v.balance
        raise Conflict, "Số dư hóa đơn đã thay đổi. Tải lại và kiểm tra." unless balance.positive? && balance == r["expected_balance"].to_i
        check!(amount.between?(0, balance) && amount <= 200_000_000_000_000, "Số tiền thu không hợp lệ.")
        [v, amount, balance]
      end
      check!(allocations.any? { |_, amount, _| amount.positive? }, "Nhập số tiền thực thu.")
      method = str("payment_method", 20, required: true)
      check!(%w[cash transfer other].include?(method), "Hình thức thanh toán không hợp lệ.")
      payer_id = optional_id("payer_visit_id")
      payer = payer_id && @p.visits.where(status: %w[open released paid]).find_by(id: payer_id)
      check!(!payer_id || payer, "Người thanh toán không thuộc hồ hoặc không còn hợp lệ.")
      note = str("note", 500)
      if payer
        name = payer.guest_name.presence || payer.customer&.name.presence || "Khách lẻ"
        combined = ["Người trả: #{name} (lượt ##{payer.id})", note].compact.join(" · ")
        check!(combined.length <= 500, "Ghi chú quá dài khi kèm tên người thanh toán.")
        @data["note"] = combined
      end
      details = allocations.filter_map do |v, amount, before|
        next unless amount.positive?
        collect!(v, amount)
        v.update!(status: "paid") if v.status == "released" && v.balance.zero?
        { visit_id: v.id, seat: v.seat, amount: amount, before: before, after: v.balance }
      end
      { received: details.sum { |r| r[:amount] }, method: method, payer_visit_id: payer_id, allocations: details }
    end

    def release_unpaid
      v = open_visit
      check!(v.balance.positive? && @data["confirm_unpaid"] == true, "Xác nhận khách đã ra về và giữ công nợ.")
      release
    end

    def release
      v = open_visit
      check!(v.balance.zero? || @data["confirm_unpaid"] == true, "Xác nhận trả ô còn nợ.")
      close_visit!(v)
      { visit_id: v.id, seat: v.seat, balance: v.balance }
    end

    def close_visit!(v)
      TournamentBridge.release!(v, @actor)
      v.update!(status: v.balance.zero? ? "paid" : "released", closed_at: Time.current, subtotal: v.calculate_total)
    end

    def checkout
      v = open_visit
      subtotal = v.calculate_total
      check!(subtotal == int("expected_subtotal", 0, 200_000_000_000_000), "Hóa đơn đã thay đổi. Kiểm tra lại trước khi thu tiền.")
      discount = int("discount", 0, subtotal - v.paid_amount - v.award_credit - v.deposit_credit - v.fish_credit - v.debt_waiver)
      v.update!(discount: discount)
      amount = v.balance
      collect!(v, amount) if amount.positive?
      close_visit!(v)
      { visit_id: v.id, seat: v.seat, amount: amount, discount: discount }
    end

    def cancel_visit
      v = open_visit
      reason = str("reason", 250, required: true)
      check!(v.paid_amount.zero? && v.award_credit.zero? && v.deposit_credit.zero? && v.fish_credit.zero? && !@p.fish_documents.where(visit_id: v.id).exists?, "Lượt đã thu hoặc cấn trừ, không được hủy trực tiếp.")
      check!(!@p.reward_claims.where(visit_id:v.id,voided_at:nil).exists? && !@p.expenses.where(visit_id:v.id,voided_at:nil,category:%w[award rung gift]).exists?, "Lượt có khoản thưởng, hãy trả ô thay vì hủy.")
      check!(!v.tournament_links.exists?, "Lượt có lịch sử giải đấu. Hãy trả ô thay vì hủy.")
      check!(!@p.fish_movements.where(visit_id: v.id,kind: "catch").where.not(outcome: "void").exists?, "Có dữ liệu cá, hãy trả ô hoặc đính chính cá trước.")
      v.update!(status: "cancelled", closed_at: Time.current, subtotal: v.calculate_total)
      { visit_id: v.id, seat: v.seat, reason: reason }
    end

    def event_for(id)
      return nil if id.nil?
      TournamentBridge.event_scope(@p).find(id)
    end

    def event_fee(event_id)
      event_for(event_id)
      mode = @data.fetch("fee_mode", "preset")
      if mode == "preset"
        setting = @p.program_finances.find_by(tournament_id: event_id)
        return [setting&.fee_mode || "base", setting&.surcharge || 0]
      end
      check!(%w[base free surcharge].include?(mode), "Chế độ phí không hợp lệ.")
      [mode, mode == "surcharge" ? int("surcharge", 1, MAX_MONEY) : 0]
    end

    def save_program_finance
      t = event_for(int("tournament_id", 1, 9_000_000_000_000_000))
      check!(t.deleted_at.nil?, "Không cấu hình giá cho chương trình đã xóa.")
      mode = str("fee_mode", 20, required: true)
      check!(%w[base free surcharge].include?(mode), "Chế độ phí không hợp lệ.")
      surcharge = mode == "surcharge" ? int("surcharge", 1, MAX_MONEY) : 0
      r = @p.program_finances.find_or_initialize_by(tournament_id: t.id)
      r.update!(fee_mode: mode, surcharge: surcharge, budget: int("budget", 0, 100_000_000_000))
      { tournament_id: t.id, fee_mode: mode, surcharge: surcharge, budget: r.budget }
    end

    def cash_method
      method = str("payment_method", 20) || "other"
      check!(%w[cash transfer other].include?(method), "Hình thức tiền không hợp lệ.")
      method
    end

    def add_expense
      t = event_for(optional_id("tournament_id"))
      category = str("category", 20) || "other"
      check!(%w[other stock fish labor utilities award rung gift event].include?(category), "Danh mục chi không hợp lệ.")
      amount = int("amount", 1, 1_000_000_000)
      credit = @data["credit_amount"].blank? ? 0 : int("credit_amount", 0, amount)
      reference = str("reference", 120)&.downcase
      check!(!reference.to_s.start_with?("sm041:", "sm043:"), "Mã nội bộ được dành riêng.")
      prize = %w[award rung gift].include?(category)
      check!(!prize || (t && reference.present?), "Chi giải/Rung/quà cần chương trình và mã khoản chi duy nhất.")
      check!(!reference || t, "Mã đối soát chỉ dùng với chương trình.")
      check!(!reference || !@p.expenses.where(tournament_id: t.id, reference: reference, voided_at: nil).exists?, "Mã khoản chi đã tồn tại.")
      v = nil
      if credit.positive?
        check!(prize && t, "Chỉ cấn trừ khoản thưởng của chương trình.")
        v = item(@p.visits.where(status: %w[open released]), "visit_id")
        check!(v.tournament_links.exists?(tournament_id: t.id), "Lượt không thuộc chương trình.")
        check!(credit <= v.balance, "Cấn trừ không được vượt số tiền khách còn nợ.")
      elsif optional_id("visit_id")
        check!(t && prize, "Chỉ gắn lượt với khoản thưởng của chương trình.")
        v = item(@p.visits.where.not(status: "cancelled"), "visit_id")
        check!(v.tournament_links.exists?(tournament_id: t.id), "Lượt không thuộc chương trình.")
      end
      if reference&.start_with?("award:", "gift:", "spontaneous:")
        check!(t && prize, "Mã chi thưởng phải thuộc chương trình.")
        t.with_lock do
          if reference.start_with?("award:")
            key = reference.delete_prefix("award:")
            result = t.manual_award_results[key] || t.confirmed_auto_awards.dig(key,"result")
            check!(category == "award" && result.present? && result["seat"].to_i.positive?, "Hạng mục chưa được xác nhận hoặc đã thay đổi.")
            if v
              identity = defined?(::SoraeTournaments::Participation) ? ::SoraeTournaments::Participation.new(t).row_key(result) : result["session_key"]
              check!(v.tournament_links.exists?(tournament_id: t.id,seat: result["seat"].to_i) && (identity.to_s.start_with?("visit:") ? identity == "visit:#{v.id}" : !identity.to_s.start_with?("legacy-") && TournamentVisit.where(tournament_id: t.id,seat: result["seat"].to_i).count == 1), "Giải thuộc lượt câu khác hoặc chưa xác định được lượt nhận.")
            end
          elsif reference.start_with?("spontaneous:")
            key = reference.delete_prefix("spontaneous:")
            reward = Array(t.spontaneous_gifts).find { |r| r["id"].to_s.downcase == key }
            check!(category == "rung" && reward && reward["delivered"] && !reward["cancelled"], "Rung đột xuất chưa trao hoặc không tồn tại.")
            if v
              links = TournamentVisit.where(tournament_id: t.id,seat: reward["seat"].to_i)
              identity = reward["session_key"]
              if defined?(::SoraeTournaments::Participation) && ::SoraeTournaments::Participation.method_defined?(:gift_key)
                identity = ::SoraeTournaments::Participation.new(t).gift_key(reward)
              end
              stamp = Time.iso8601(identity.to_s) rescue nil
              correct = identity.to_s.start_with?("visit:") ? identity == "visit:#{v.id}" : stamp && stamp.to_i == v.started_at.to_i && links.count == 1
              check!(links.exists?(visit_id: v.id) && correct, "Rung thuộc lượt câu khác hoặc chưa xác định được lượt nhận.")
            end
          else
            match = /\Agift:(\d+):(\d+)\z/.match(reference)
            check!(match && %w[gift rung].include?(category), "Mã quà không hợp lệ.")
            gift = t.gift_programs.find(match[1])
            grant = gift.grants.find(match[2])
            check!(grant.delivered_at.present?, "Chỉ ghi chi sau khi đã xác nhận trao quà.")
            if v
              check!(v.tournament_links.exists?(tournament_id: t.id,seat: grant.seat) && (grant.session_key.to_s.start_with?("visit:") ? grant.session_key == "visit:#{v.id}" : TournamentVisit.where(tournament_id: t.id,seat: grant.seat).count == 1), "Quà thuộc lượt câu khác hoặc chưa xác định được lượt nhận.")
            end
          end
        end
      end
      r = @p.expenses.create!(actor_id: @actor.id, name: str("name", 120, required: true), amount: amount,
        tournament_id: t&.id, category: category, payment_method: cash_method, reference: reference,
        credit_amount: credit, visit_id: v&.id, spent_at: Time.current, note: str("note", 500))
      if credit.positive?
        v.update!(award_credit: v.award_credit + credit)
        v.update!(status: "paid") if v.status == "released" && v.balance.zero?
      end
      { expense_id: r.id, amount: r.amount, cash_amount: r.cash_amount, credit: credit, tournament_id: t&.id, visit_id: v&.id, reference: reference }
    end

    # Separate everyday reward command. Existing tournament awards and payments
    # are untouched; the same expense ledger owns the cash and credit portions.
    def grant_visit_reward
      v = open_visit
      kind = str("kind", 20, required: true)
      check!(%w[cash gift].include?(kind), "Chọn Rung tiền hoặc quà hiện vật.")
      if kind == "gift"
        return { visit_id: v.id, kind: kind, name: str("gift_name", 250, required: true) }
      end
      amount = int("amount", 1, 1_000_000_000)
      mode = str("mode", 20, required: true)
      check!(%w[cash transfer offset later].include?(mode), "Chọn hình thức trao thưởng.")
      due = v.balance
      raise Conflict, "Số dư đã thay đổi; kiểm tra lại." unless due == int("expected_balance", 0, 200_000_000_000_000)
      credit = mode == "offset" ? [amount, due].min : 0
      cash = amount - credit
      if mode == "later" || (mode == "offset" && @data["payout_method"] == "later" && cash.positive?)
        check!(!v.tournament_links.exists?, "Thưởng chờ trả dùng cho lượt câu thường; xử lý thưởng giải ở trang giải.")
        check!(@data["confirmed"] == true, "Xác nhận ghi nhận thưởng và phần cấn trừ thực tế.")
        claim = @p.reward_claims.create!(visit_id:v.id,actor_id:@actor.id,kind:"rung",name:"Rung đột xuất · Ô #{v.seat}",quantity:1,amount:amount,proof:str("note",500))
        result = {visit_id:v.id,kind:kind,reward_claim_id:claim.id,amount:amount,credit:0,cash_amount:0,remaining:amount}
        if credit.positive?
          original = @data
          begin
            @data = {"claim_id"=>claim.id,"amount"=>credit,"method"=>"offset","confirmed"=>true}
            result.merge!(settle_reward)
          ensure
            @data = original
          end
        end
        return result.merge(amount:amount,remaining:claim.reload.balance,balance:v.reload.balance)
      end
      method = mode == "offset" ? (cash.positive? ? str("payout_method", 20, required: true) : "other") : mode
      check!(%w[cash transfer other].include?(method) && (!cash.positive? || %w[cash transfer].include?(method)), "Chọn cách trả tiền thưởng.")
      check!(@data["confirmed"] == true, "Xác nhận đã trao thưởng và/hoặc cấn trừ.")
      note = str("note", 500)
      link = v.tournament_links.where(released_at: nil).order(:id).last
      r = @p.expenses.create!(actor_id: @actor.id, name: "Rung đột xuất · Ô #{v.seat}", amount: amount,
        category: "rung", tournament_id: link&.tournament_id, visit_id: v.id,
        reference: "sm043:rung:#{SecureRandom.uuid}", payment_method: method,
        credit_amount: credit, spent_at: Time.current, note: note)
      v.update!(award_credit: v.award_credit + credit) if credit.positive?
      { visit_id: v.id, kind: kind, expense_id: r.id, amount: amount, credit: credit,
        cash_amount: cash, balance: v.balance }
    end

    def void_expense
      r = item(@p.expenses.where(voided_at: nil), "expense_id")
      check!(!r.reference.to_s.start_with?("sm041:", "sm043:rung:sm044:"), "Giao dịch đồng bộ không được hủy trực tiếp từ sổ thu chi.")
      reason = str("reason", 250, required: true)
      # Void only erroneous entries, never claim a real-world refund. Keep the audit.
      if r.credit_amount.positive?
        v = @p.visits.find(r.visit_id)
        check!(v.award_credit >= r.credit_amount, "Dữ liệu cấn trừ không hợp lệ.")
        v.update!(award_credit: v.award_credit - r.credit_amount)
        v.update!(status: "released") if v.status == "paid" && v.balance.positive?
      end
      r.update!(voided_at: Time.current)
      { expense_id: r.id, reason: reason, restored_debt: r.credit_amount }
    end

    def add_income
      t = event_for(optional_id("tournament_id"))
      category = str("category", 20, required: true)
      check!(%w[sponsor other].include?(category), "Khoản thu khác không dùng để thu lại tiền ca/dịch vụ.")
      reference = str("reference", 120)&.downcase
      check!(!reference.to_s.start_with?("sm041:"), "Mã nội bộ được dành riêng.")
      check!(!reference || t, "Mã đối soát chỉ dùng với chương trình.")
      check!(!reference || !@p.incomes.where(tournament_id: t.id, reference: reference, voided_at: nil).exists?, "Mã khoản thu đã tồn tại.")
      r = @p.incomes.create!(actor_id: @actor.id, name: str("name", 120, required: true), category: category,
        tournament_id: t&.id, amount: int("amount", 1, 1_000_000_000), payment_method: cash_method,
        received_at: Time.current, reference: reference, note: str("note", 500))
      { income_id: r.id, amount: r.amount, tournament_id: t&.id }
    end

    def void_income
      r = item(@p.incomes.where(voided_at: nil), "income_id")
      check!(!r.reference.to_s.start_with?("sm041:"), "Giao dịch đồng bộ không được hủy trực tiếp từ sổ thu chi.")
      reason = str("reason", 250, required: true)
      r.update!(voided_at: Time.current)
      { income_id: r.id, reason: reason }
    end
  end
end
