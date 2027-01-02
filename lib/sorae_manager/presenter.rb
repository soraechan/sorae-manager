# frozen_string_literal: true

require "date"
require_relative "visit_history"

module ::SoraeManager
  class Presenter
    ZONE = "Asia/Ho_Chi_Minh"
    PAGE_SIZE = 50

    def self.pond_row(pond, profile_id = nil)
      logo = pond.respond_to?(:logo_upload) ? pond.logo_upload : nil
      { id: pond.id, name: pond.name, address: pond.address, slug: pond.slug, configured: profile_id.present?,
        logo_url: logo && !logo.secure? ? Discourse.store.cdn_url(logo.url) : nil }
    end

    def initialize(profile)
      @p = profile
    end

    def today
      Time.current.in_time_zone(ZONE).to_date
    end

    def range(day)
      zone = Time.find_zone!(ZONE)
      day.in_time_zone(zone)...(day + 1).in_time_zone(zone)
    end

    def program_gift_rows(v, link)
      return [] unless link && defined?(::SoraeTournaments::GiftGrant) && ::SoraeTournaments::GiftGrant.column_names.include?("session_key")
      @gift_ledgers ||= {}
      ledger = @gift_ledgers[link.tournament_id] ||= begin
        fish = ::SoraeTournaments::Weighing.where(tournament_id: link.tournament_id).pluck(:id, :manager_visit_id).to_h
        result = Hash.new { |h, k| h[k] = [] }
        ::SoraeTournaments::GiftProgram.where(tournament_id: link.tournament_id).includes(:grants).each do |program|
          groups = Hash.new { |h, k| h[k] = { title: k[1], reward: k[2], total: 0, pending: 0, delivered: 0 } }
          program.grants.reject(&:revoked_at).each do |g|
            ids = g.fish_ids.map { |id| fish[id] }.uniq
            visit_id = if g.session_key.to_s.start_with?("visit:")
              g.session_key.delete_prefix("visit:").to_i
            elsif ids.length == 1
              ids.first
            end
            next unless visit_id
            row = groups[[visit_id, g.title_label, g.reward_label]]
            row[:total] += 1
            if g.delivered_at
              row[:delivered] += 1
            else
              row[:pending] += 1
            end
          end
          groups.each { |k, row| result[k.first] << row }
        end
        result
      end
      ledger[v.id]
    end

    # Stable recorded visit identity; never attribute an old catch to the
    # current occupant. Standalone visits count by local arrival day.
    def session_ca(visit, seat, tournament_id = nil)
      return nil unless visit && visit.status != "cancelled"
      if tournament_id && defined?(::SoraeTournaments::Participation)
        @participations ||= {}
        unless @participations.key?(tournament_id)
          t = ::SoraeTournaments::Tournament.find_by(id: tournament_id, pond_id: @p.pond_id, deleted_at: nil)
          @participations[tournament_id] = t && ::SoraeTournaments::Participation.new(t)
        end
        participation = @participations[tournament_id]
        key = "visit:#{visit.id}"
        return participation.ca_label(key) if participation && participation.info(key)&.dig(:seat) == seat
        return nil
      end
      return nil unless visit.seat == seat && visit.initial_seat == seat
      day = visit.started_at.in_time_zone("Asia/Ho_Chi_Minh").to_date
      @standalone_ca ||= {}
      key = [seat, day]
      ids = @standalone_ca[key] ||= @p.visits.where(seat: seat, initial_seat: seat, started_at: range(day))
        .where.not(status: "cancelled").order(created_at: :asc, id: :asc).pluck(:id)
      index = ids.index(visit.id)
      ids.size > 1 && index ? "Ca #{index + 1}" : nil
    end

    def visit_row(v, line_rows: true)
      lines = v.lines.to_a
      catches = v.catches.to_a.reject { |r| r.live_weighing_id.present? }
      active = lines.reject(&:voided_at)
      fee = active.select { |l| l.kind == "fishing" }.sum { |l| l.unit_price * l.quantity }
      event_fee = active.select { |l| l.kind == "event_fee" }.sum { |l| l.unit_price * l.quantity }
      service = active.select { |l| l.kind == "service" }.sum { |l| l.unit_price * l.quantity }
      fish_sale = active.select { |l| l.kind == "fish_sale" }.sum { |l| l.unit_price * l.quantity }
      link = v.tournament_links.order(:id).last
      live_scope = if link && TournamentBridge.supported? && ::SoraeTournaments::Weighing.column_names.include?("manager_visit_id")
        ::SoraeTournaments::Weighing.valid_records.where(tournament_id: link.tournament_id, manager_visit_id: v.id)
      end
      live_fish = live_scope ? live_scope.count : 0
      live_catches = line_rows && link && link.released_at.nil? && live_scope ? live_scope.order(id: :desc).pluck(:id, :species, :weight_grams, :caught_at, :weighed_at).map { |id,species,grams,caught,weighed| { id: "live:#{id}", species: species, grams: grams, quantity: 1, occurred_at: caught || weighed } } : []
      { 
        session_ca: (session_ca(v, link.seat, link.tournament_id) if link),
        program_gifts: program_gift_rows(v, link), tournament_id: link&.tournament_id, tournament_active: link.present? && link.released_at.nil?,
        balance: v.status == "cancelled" ? 0 : fee + event_fee + service + fish_sale - v.discount - v.paid_amount - v.award_credit - v.deposit_credit - v.fish_credit - v.debt_waiver,
        id: v.id, seat: v.seat, initial_seat: v.initial_seat, customer_id: v.customer_id,
        guest_name: v.guest_name, guest_phone: v.guest_phone || v.customer&.phone, started_at: v.started_at.iso8601, ends_at: v.ends_at.iso8601,
        closed_at: v.closed_at&.iso8601, status: v.status, note: v.note, fee: fee, event_fee: event_fee, service: service, award_credit: v.award_credit,
        subtotal: fee + event_fee + service + fish_sale, fish_sale: fish_sale, deposit_credit: v.deposit_credit, fish_credit: v.fish_credit, debt_waiver: v.debt_waiver, paid_amount: v.paid_amount, discount: v.discount, payment_method: v.payment_method, payment_note: v.payment_note,
        fish_count: catches.reject(&:voided_at).sum(&:quantity) + live_fish,
        live_fish_count: live_fish, live_catches: live_catches,
        lines: line_rows ? lines.map { |l| l.slice(:id, :kind, :name, :category_name, :unit, :unit_price, :quantity, :minutes, :voided_at, :void_reason) } : [],
        catches: line_rows ? catches.map { |r| r.slice(:id, :quantity, :grams, :species, :fish_type_id, :note, :voided_at, :occurred_at, :reported_seat, :reported_guest) } : [],
      }
    end

    # A separate, paginated read for the operations-page invoice list. Do not
    # alter the existing state/finance/report response contracts or money formulas.
    def billing(filter, query, page, period: "all")
      scope = @p.visits.where(status: %w[open released paid])
      # Open subtotals are not persisted until closing. Use actual active lines,
      # exactly as Visit#balance does; no cash or credit is counted twice.
      balance = "((CASE WHEN status = 'open' THEN COALESCE((SELECT SUM(unit_price * quantity) FROM sorae_manager_lines WHERE visit_id = sorae_manager_visits.id AND voided_at IS NULL), 0) ELSE subtotal END) - discount - paid_amount - award_credit - deposit_credit - fish_credit - debt_waiver)"
      active_due = scope.where(status: "open").sum(Arel.sql(balance))
      debt = scope.where(status: "released").sum(Arel.sql(balance))
      manual = @p.manual_debts.sum(Arel.sql("amount - paid - waived"))
      # The quick collection board only: retain global debt totals and the
      # legacy API default; never restrict a still-open visit by its start date.
      day = today
      midnight = range(day).begin
      yesterday_start = range(day - 1).begin
      recent = scope.where("status = 'open' OR (COALESCE(closed_at, started_at) >= ? AND COALESCE(closed_at, started_at) < ?)", yesterday_start, range(day).end)
      display_scope = period == "recent" ? recent : scope
      filtered = case filter
      when "active" then display_scope.where(status: "open")
      when "due" then display_scope.where(status: "open").where("#{balance} > 0")
      when "debt" then display_scope.where(status: "released").where("#{balance} > 0")
      when "paid" then display_scope.where("#{balance} = 0")
      else display_scope
      end
      if query.present?
        q = query.strip
        if q.match?(/\A#\d{1,15}\z/)
          filtered = filtered.where(id: q.delete_prefix("#").to_i)
        elsif q.match?(/\Aô\s*\d{1,3}\z/i)
          filtered = filtered.where(seat: q.gsub(/[^0-9]/, "").to_i)
        else
          pattern = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
          filtered = filtered.where("guest_name ILIKE :q OR guest_phone ILIKE :q OR CAST(seat AS TEXT) = :exact OR CAST(id AS TEXT) = :exact OR (guest_name IS NULL AND :guest ILIKE :q)", q: pattern, exact: q, guest: "Khách lẻ")
        end
      end
      status_counts = display_scope.group(:status).count
      counts = { all: status_counts.values.sum, active: status_counts.fetch("open", 0),
        due: display_scope.where(status: "open").where("#{balance} > 0").count,
        debt: scope.where(status: "released").where("#{balance} > 0").count,
        paid: display_scope.where("#{balance} = 0").count }
      count = filtered.count
      page = [page, [1, (count + PAGE_SIZE - 1) / PAGE_SIZE].max].min
      ordered = filtered
      if period == "recent"
        # Today and still-open older visits precede yesterday's closed visits;
        # an entire page of historical debt cannot crowd out active seats.
        date_sql = scope.klass.connection.quote(midnight)
        ordered = ordered.order(Arel.sql("CASE WHEN status = 'open' OR COALESCE(closed_at, started_at) >= #{date_sql} THEN 0 ELSE 1 END"))
      end
      rows = ordered.order(Arel.sql("CASE WHEN #{balance} > 0 THEN 0 ELSE 1 END"), Arel.sql("CASE WHEN status = 'open' THEN 0 ELSE 1 END"), id: :desc)
        .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).includes(:lines, :customer).map do |v|
          active = v.lines.reject(&:voided_at)
          subtotal = active.sum { |l| l.unit_price * l.quantity }
          v.slice(:id, :seat, :status, :started_at, :ends_at, :closed_at, :paid_amount, :discount, :award_credit, :deposit_credit, :fish_credit, :debt_waiver).merge(
            session_ca: session_ca(v, v.seat, v.tournament_links.order(:id).last&.tournament_id),
            guest_name: v.guest_name.presence || v.customer&.name, subtotal: subtotal,
            balance: subtotal - v.discount - v.paid_amount - v.award_credit - v.deposit_credit - v.fish_credit - v.debt_waiver)
        end
      { revision: @p.revision, active_due: active_due, debt: debt, manual_debt: manual, counts: counts, total: count, page: page, rows: rows, period: period, today: day.iso8601, yesterday: (day - 1).iso8601 }
    end

    def billing_detail(v, page)
      scope = v.payments.order(paid_at: :desc, id: :desc)
      { visit: visit_row(v), rewards: VisitHistory.new(@p, v).reward_data, page: page, payment_count: scope.count,
        payments: FinanceReport.actor_rows(scope.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).to_a) { |r| r.slice(:id, :amount, :payment_method, :paid_at, :note, :actor_id) } }
    end

    def plan_rows
      rows = @p.plans.order(:minutes,:id).to_a
      order = Array(@p.module_settings["plan_order"])
      rows.sort_by! { |r| order.index(r.id) || order.length + rows.index(r) } if order.any?
      rows.map { |r| r.slice(:id,:name,:minutes,:price,:active).merge(group_id: (@p.module_settings["plan_groups_by_id"] || {})[r.id.to_s]) }
    end

    def state
      visits = @p.visits.where(status: "open").includes(:lines, :catches).order(:seat).map { |v| visit_row(v) }
      # Additive summaries for active-seat cards, with grouped queries instead
      # of per-seat ledger/history loads.
      ids = visits.map { |v| v[:id] }
      if ids.any?
        sums = @p.expenses.where(visit_id: ids, category: %w[award rung gift], voided_at: nil)
          .group(:visit_id).pluck(:visit_id, Arel.sql("SUM(amount)"), Arel.sql("SUM(credit_amount)"))
          .to_h { |id, amount, credit| [id, [amount, credit]] }
        gift_counts = @p.events.where(operation: "grant_visit_reward")
          .where("details ->> 'kind' = 'gift' AND details ->> 'visit_id' IN (?)", ids.map(&:to_s))
          .group(Arel.sql("details ->> 'visit_id'")).count
        managed_gifts = @p.reward_claims.where(visit_id: ids,voided_at: nil).where.not(gift_delivered_at: nil).group(:visit_id).sum(:quantity)
        claims = @p.reward_claims.where(visit_id:ids,voided_at:nil).group_by(&:visit_id)
        award_rows = @p.expenses.where(visit_id:ids,category:%w[award rung gift],voided_at:nil).order(id: :desc).group_by(&:visit_id)
        gift_rows = @p.events.where(operation:"grant_visit_reward").where("details ->> 'kind' = 'gift' AND details ->> 'visit_id' IN (?)",ids.map(&:to_s)).group_by { |e| e.details["visit_id"].to_i }
        visits.each do |v|
          amount, credit = sums.fetch(v[:id], [0, 0])
          pending = Array(claims[v[:id]]).sum(&:balance)
          v[:visit_reward_rows] = Array(award_rows[v[:id]]).map { |r| {id:"expense-#{r.id}",name:r.name,amount:r.amount,credit:r.credit_amount,paid:r.cash_amount,at:r.spent_at,image_ids:r.image_ids} } +
            Array(gift_rows[v[:id]]).map { |r| {id:"gift-#{r.id}",name:r.details["name"],gift:true,at:r.created_at} } +
            Array(claims[v[:id]]).select { |r| r.balance>0 || r.gift_name }.map { |r| {id:"claim-#{r.id}",claim_id:r.id,name:r.name,gift_name:r.gift_name,balance:r.balance,at:r.created_at,visit_due:v[:balance],gift_pending:r.gift_name.present? && !r.gift_delivered_at,visit_id:v[:id]} }
          v[:visit_reward_summary] = { total: amount+pending, offset: credit, cash: amount - credit, pending:pending, gift_count: gift_counts.fetch(v[:id].to_s, 0)+managed_gifts.fetch(v[:id],0) }
        end
      end
      debts = @p.visits.where(status: "released").order(closed_at: :desc, id: :desc)
      customer_debt = BusinessReport.debt_totals(@p)
      protected_seat_events = Hash.new { |h,k| h[k] = [] }
      TournamentBridge.event_scope(@p).where(deleted_at: nil,status: %w[running settling]).each do |t|
        t.seat_assignments.booked.pluck(:seat).each { |seat| protected_seat_events[seat] << t.id }
      end
      protected_seats = protected_seat_events.keys
      stats = @p.visits.where.not(status: "cancelled").group(:customer_id).sum(:paid_amount)
      counts = @p.visits.where(status: "paid").group(:customer_id).count
      dates = @p.visits.where(status: "paid").group(:customer_id).maximum(:closed_at)
      policies = @p.program_finances.index_by(&:tournament_id)
      events = ::SoraeTournaments::Tournament.where(pond_id: @p.pond_id, owner_id: @p.pond.owner_id, deleted_at: nil)
        .order(Arel.sql("CASE WHEN status IN ('open','running','settling') THEN 0 ELSE 1 END"), starts_at: :desc).limit(100).map do |t|
          policy = policies[t.id]
          t.slice(:id, :title, :status, :program_kind, :public_slug, :starts_at, :ends_at, :actual_started_at, :stopped_at, :mode, :capacity, :fee_vnd).merge(competition: t.competition?, booked_count: t.seat_assignments.booked.count,
            excluded_seats: t.respond_to?(:excluded_seats) ? t.excluded_seats : [],
            fee_mode: policy&.fee_mode || "base", surcharge: policy&.surcharge || 0, budget: policy&.budget || 0)
        end
      {
        pond: self.class.pond_row(@p.pond, @p.id).merge(archived_at: @p.archived_at),
        profile: @p.slice(:id, :seat_count, :warning_minutes, :revision, :archived_at),
        now: Time.current.iso8601,
        categories: @p.categories.order(:name).map { |r| r.slice(:id, :name, :active) },
        products: @p.products.order(:name).map { |r| r.slice(:id, :category_id, :name, :unit, :price, :active) },
        plans: plan_rows,
        plan_groups: Array(@p.module_settings["plan_groups"]),
        customers: @p.customers.order(:name, :id).map do |r|
          r.slice(:id, :name, :phone, :tier, :note, :active, :avatar_id).merge(
            debt: customer_debt.fetch(r.id,0), visits: counts.fetch(r.id, 0), spent: stats.fetch(r.id, 0), last_visit: dates[r.id]&.iso8601)
        end,
        visits: visits,
        debts: debts.limit(100).includes(:lines, :catches).map { |v| visit_row(v, line_rows: false) },
        debt_count: debts.count,
        integration_available: TournamentBridge.supported?,
        full_integration_available: TournamentBridge.full_supported?,
        bookings: @p.bookings.where(status: "reserved").where("ends_at IS NULL OR tournament_id IS NOT NULL").order(:seat).map { |r| BusinessReport.booking_row(r) },
        calendar_bookings: @p.bookings.where(status: "reserved").where.not(ends_at: nil).order(:arrival_at,:id).limit(1000).map { |r| BusinessReport.booking_row(r) },
        protected_seats: protected_seats, protected_seat_events: protected_seat_events, locked_seats: Array(@p.module_settings["locked_seats"]),
        booking_total: @p.bookings.where(status: "reserved").count,
        fish_types: @p.fish_types.order(:name,:id).map { |r| r.slice(:id,:name,:buy_price,:wholesale_price,:retail_price,:buy_active,:stock_grams,:stock_cost,:catalog_active,:catalog_group) },
        fish_documents: @p.fish_documents.order(id: :desc).limit(100).map { |r| BusinessReport.fish_row(r) },
        fish_open_documents: @p.fish_documents.where("total > cash_settled + offset_amount + invoice_amount").order(id: :desc).limit(100).map { |r| BusinessReport.fish_row(r) },
        day_closes: @p.day_closes.order(business_day: :desc).limit(100).map { |r| r.slice(:id,:business_day,:actor_id,:snapshot,:created_at) },
        old_debt: customer_debt.values.sum,
        summary: totals(today).merge(unpaid: visits.sum { |r| r[:balance] } + customer_debt.values.sum, occupied: visits.length),
        live_events: events,
      }
    end

    def totals(day)
      period = range(day)
      paid = @p.visits.where(status: %w[paid released], closed_at: period)
      transactions = Payment.where(visit_id: @p.visits.select(:id), paid_at: period)
      fee = Line.where(visit_id: paid.select(:id), kind: "fishing", voided_at: nil).sum("unit_price * quantity")
      service = Line.where(visit_id: paid.select(:id), kind: "service", voided_at: nil).sum("unit_price * quantity")
      expense_rows = @p.expenses.where(spent_at: period, voided_at: nil)
      income_rows = @p.incomes.where(received_at: period, voided_at: nil)
      credit = expense_rows.sum(:credit_amount)
      expenses = expense_rows.sum(:amount) - credit
      other_income = income_rows.sum(:amount)
      event_fee = Line.where(visit_id: paid.select(:id), kind: "event_fee", voided_at: nil).sum("unit_price * quantity")
      fish_sale = Line.where(visit_id: paid.select(:id),kind:"fish_sale",voided_at:nil).sum("unit_price * quantity")
      { fish_sale: fish_sale, deposit_credit: paid.sum(:deposit_credit), fish_credit: paid.sum(:fish_credit), debt_waiver: paid.sum(:debt_waiver), date: day.iso8601, paid: transactions.sum(:amount) + other_income, visit_paid: transactions.sum(:amount), other_income: other_income, fee: fee, event_fee: event_fee, service: service, award_credit: credit, expense_value: expenses + credit, discount: paid.sum(:discount),
        receipt_count: transactions.count, expenses: expenses, cash: transactions.where(payment_method: "cash").sum(:amount) + income_rows.where(payment_method: "cash").sum(:amount),
        transfer: transactions.where(payment_method: "transfer").sum(:amount) + income_rows.where(payment_method: "transfer").sum(:amount), other: transactions.where(payment_method: "other").sum(:amount) + income_rows.where(payment_method: "other").sum(:amount) }
    end

    def customer_history(customer, page)
      visits = @p.visits.where(customer_id: customer.id).order(started_at: :desc, id: :desc)
      paid = visits.where(status: "paid")
      { customer: customer.slice(:id, :name), total: visits.count, page: page,
        paid: visits.where.not(status: "cancelled").sum(:paid_amount), paid_count: paid.count,
        debt: BusinessReport.debt_totals(@p).fetch(customer.id,0),
        manual_debts: @p.manual_debts.where(customer_id: customer.id).order(id: :desc).limit(100).map { |r| r.slice(:id,:amount,:paid,:waived,:reason,:created_at).merge(balance: r.balance) },
        debt_events: @p.events.where(operation: %w[customer_debt_pay customer_debt_adjust receive]).where("details ->> 'customer_id' = ? AND (operation <> 'receive' OR (details ->> 'prior_debt_received')::bigint > 0)", customer.id.to_s).order(id: :desc).limit(100).map { |r| r.slice(:id,:operation,:details,:actor_id,:created_at) },
        fish_documents: @p.fish_documents.where(customer_id: customer.id).order(id: :desc).limit(100).map { |r| BusinessReport.fish_row(r) },
        visits: visits.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).includes(:lines, :catches).map { |v| visit_row(v, line_rows: false) } }
    end

    def export_rows(day)
      period = range(day)
      summary = totals(day)
      receipts = @p.visits.where(status: %w[paid released cancelled], closed_at: period)
      expenses = @p.expenses.where(spent_at: period)
      transactions = Payment.where(visit_id: @p.visits.select(:id), paid_at: period)
      incomes = @p.incomes.where(received_at: period)
      raise RuleError, "Quá 10.000 bản ghi trong ngày; dùng báo cáo phân trang." if receipts.count + expenses.count + transactions.count + incomes.count > 10_000
      rows = [["Ngày", day.iso8601], ["Đã thu", summary[:paid]], ["Tiền câu lượt đóng", summary[:fee]],
        ["Phí giải lượt đóng",summary[:event_fee]],["Dịch vụ lượt đóng", summary[:service]],["Thu khác",summary[:other_income]],["Cấn trừ thưởng",summary[:award_credit]], ["Giảm giá", summary[:discount]], ["Chi phí đã ghi", summary[:expenses]],
        ["Thu trừ chi đã ghi (không phải lợi nhuận kế toán)", summary[:paid] - summary[:expenses]], [],
        ["Loại", "Mã", "Ô", "Tên khách / nội dung", "Giờ VN", "Trạng thái", "Tiền câu", "Dịch vụ", "Giảm", "Đã thu", "Hình thức", "Chi phí tiền", "Phí giải", "Cấn trừ", "Người giao dịch"]]
      receipts.includes(:lines, :catches).find_each do |v|
        r = visit_row(v, line_rows: false)
        rows << ["Lượt câu", v.id, v.seat, v.guest_name, v.closed_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"),
          v.status, r[:fee], r[:service], v.discount, nil, nil, nil, r[:event_fee], v.award_credit]
      end
      names = User.where(id:(transactions.pluck(:actor_id)+incomes.pluck(:actor_id)+expenses.pluck(:actor_id)).compact.uniq).pluck(:id,:username).to_h
      actor_label = ->(r) { names[r.actor_id] || (r.actor_id ? "ID #{r.actor_id}" : "Không lưu") }
      transactions.includes(:visit).find_each do |payment|
        rows << ["Thu tiền", payment.id, payment.visit.seat, "Lượt ##{payment.visit_id}", payment.paid_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"), "recorded", nil, nil, nil, payment.amount, payment.payment_method, nil,nil,nil,actor_label.call(payment)]
      end
      incomes.find_each do |r|
        rows << ["Thu khác",r.id,nil,r.name,r.received_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"),r.voided_at ? "cancelled" : "recorded",nil,nil,nil,r.voided_at ? 0 : r.amount,r.payment_method,nil,nil,nil,actor_label.call(r)]
      end
      expenses.find_each do |e|
        rows << ["Chi phí", e.id, nil, e.name, e.spent_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"),
          e.voided_at ? "cancelled" : "recorded", nil, nil, nil, nil, nil, e.voided_at ? 0 : e.cash_amount, nil, e.voided_at ? 0 : e.credit_amount,actor_label.call(e)]
      end
      rows
    end

    def report(day, page, expense_page, audit_page)
      period = range(day)
      scope = @p.visits.where(status: %w[paid released cancelled], closed_at: period).order(closed_at: :desc, id: :desc)
      expense_scope = @p.expenses.where(spent_at: period).order(spent_at: :desc, id: :desc)
      audits = @p.events.where(created_at: period).order(id: :desc)
      {
        summary: totals(day), page: page, total: scope.count,
        payment_total: Payment.where(visit_id: @p.visits.select(:id), paid_at: period).count,
        payments: FinanceReport.actor_rows(Payment.where(visit_id: @p.visits.select(:id), paid_at: period).order(paid_at: :desc, id: :desc).limit(100).to_a) { |r| r.slice(:id,:visit_id,:amount,:payment_method,:paid_at,:note) },
        receipts: scope.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).includes(:lines, :catches).map { |v| visit_row(v) },
        expense_page: expense_page, expense_total: expense_scope.count,
        expenses: FinanceReport.actor_rows(expense_scope.offset((expense_page - 1) * PAGE_SIZE).limit(PAGE_SIZE).to_a) { |r| r.slice(:id, :name, :amount, :spent_at, :note, :voided_at, :category, :tournament_id, :reference, :credit_amount, :visit_id, :payment_method).merge(cash_amount: r.cash_amount) },
        incomes: FinanceReport.actor_rows(@p.incomes.where(received_at: period).order(received_at: :desc,id: :desc).limit(100).to_a) { |r| r.slice(:id,:name,:category,:amount,:payment_method,:received_at,:reference,:note,:voided_at,:tournament_id) },
        audit_page: audit_page, audit_total: audits.count,
        audit: FinanceReport.actor_rows(audits.offset((audit_page - 1) * PAGE_SIZE).limit(PAGE_SIZE).to_a) { |r| r.slice(:id, :actor_id, :operation, :details, :created_at) },
      }
    end
  end
end
