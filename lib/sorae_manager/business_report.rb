# frozen_string_literal: true
module ::SoraeManager
  class BusinessReport
    def initialize(profile)
      @p = profile
    end

    def self.balance_sql
      "subtotal - discount - paid_amount - award_credit - deposit_credit - fish_credit - debt_waiver"
    end

    def self.debt_totals(p)
      v = p.visits.where(status: "released").group(:customer_id).sum(Arel.sql(balance_sql))
      m = p.manual_debts.group(:customer_id).sum(Arel.sql("amount - paid - waived"))
      v.merge(m) { |_key,a,b| a+b }
    end

    def self.fish_row(r, settlements: false)
      row = r.slice(:id,:kind,:mode,:party,:visit_id,:customer_id,:tournament_id,:actor_id,:items,:extra,:original_total,:total,:cost,:cash_settled,:offset_amount,:invoice_amount,:reason,:note,:attachment_ref,:created_at,:occurred_at)
      row.merge(actor:User.find_by(id:r.actor_id)&.username,balance: r.balance, settlements: settlements ? r.settlements.order(:id).map { |s| s.slice(:id,:method,:amount,:created_at,:actor_id).merge(actor:User.find_by(id:s.actor_id)&.username) } : [])
    end

    def self.booking_row(r)
      r.slice(:id,:seat,:customer_id,:guest_name,:guest_phone,:arrival_at,:ends_at,:plan_id,:deposit_amount,:deposit_method,:note,:status,:tournament_id,:checked_in_visit_id)
    end

    def data(first,last,page: 1,actor: nil,operation: nil,detail: false,query: nil,audit_size: 50,audit_page: nil,category: nil)
      zone = Time.find_zone!(Presenter::ZONE)
      period = first.in_time_zone(zone)...(last+1).in_time_zone(zone)
      finance = FinanceReport.new(@p,period: period)
      cash = finance.totals
      day_key = ->(column) { Arel.sql("DATE(#{column} + INTERVAL '7 hours')") }
      payments = finance.payments.group(day_key.call("paid_at")).sum(:amount).transform_keys(&:to_s)
      incomes = finance.incomes.where(voided_at: nil).group(day_key.call("received_at")).sum(:amount).transform_keys(&:to_s)
      expenses = finance.expenses.where(voided_at: nil).group(day_key.call("spent_at")).sum(Arel.sql("amount - credit_amount")).transform_keys(&:to_s)
      daily = (first..last).map { |day| { day: day.iso8601, received: payments.fetch(day.iso8601,0)+incomes.fetch(day.iso8601,0), expense: expenses.fetch(day.iso8601,0) } }

      visits = @p.visits.where.not(status: "cancelled").where(started_at: period)
      lines = Line.where(visit_id: @p.visits.where.not(status: "cancelled").select(:id),created_at: period,voided_at: nil)
      by_kind = lines.group(:kind).sum(Arel.sql("unit_price * quantity"))
      services = lines.where(kind: "service").group(:name).sum(:quantity).sort_by { |name,n| [-n,name] }.first(20).map { |n,q| { name: n, quantity: q } }
      seats = visits.group(:initial_seat).count.sort_by { |n,c| [-c,n] }.first(20).map { |n,c| { seat: n, count: c } }
      identifiable = visits.where.not(customer_id: nil)
      distinct = identifiable.distinct.count(:customer_id)
      returning = identifiable.where(customer_id: @p.visits.where.not(status: "cancelled").where("started_at < ?",period.begin).select(:customer_id)).distinct.count(:customer_id)
      fish = @p.fish_documents.where("COALESCE(occurred_at, created_at) >= ? AND COALESCE(occurred_at, created_at) < ?",period.begin,period.end)
      # Money paid later appears in Income/Expense in the payment's day, not again as a sale.
      grouped = fish.group(:kind,:mode).sum(:total)
      fish_summary = grouped.map do |(kind,mode), total|
        scope = fish.where(kind: kind,mode: mode)
        grams = scope.pluck(:items).sum { |items| items.sum { |r| r["grams"].to_i } }
        { kind: kind,mode: mode,total: total,grams: grams,cost: scope.sum(:cost) }
      end
      debt = self.class.debt_totals(@p)
      all_fish = @p.fish_documents
      scope = @p.events.where(created_at: period)
      actor_ids = @p.events.where(created_at:period).distinct.pluck(:actor_id)
      actor_list = User.where(id:actor_ids).pluck(:id,:username).to_h
      scope = scope.where(actor_id: actor) if actor.present?
      scope = scope.where(operation: operation) if operation.present?
      groups = {
        "fish"=>%w[record_catch edit_catch managed_catch resolve_fish void_catch void_managed_catch fish_document fish_settlement inventory_stock inventory_reconcile inventory_type save_fish_catalog save_fish_type save_fish_group delete_fish_group delete_fish_catalog order_fish_group],
        "reward"=>%w[grant_visit_reward claim_reward settle_reward void_reward quick_reward save_reward_rule delete_reward_rule ring_stock],
        "finance"=>%w[pay batch_pay checkout add_income add_expense void_income void_expense close_day customer_debt_pay customer_debt_adjust],
        "visit"=>%w[receive extend edit_session edit_guest move release release_unpaid batch_release book book_calendar move_booking cancel_booking cancel_visit],
        "service"=>%w[add_service add_services void_line save_category save_product],
        "settings"=>%w[configure save_plan save_plan_group delete_plan_group delete_plan order_plan save_modules save_layout order_modules save_dashboard save_member remove_member save_overview_mode save_quick_visibility]
      }
      scope = scope.where(operation:groups.fetch(category,[])) if category.present?
      if query.present?
        like = "%#{ActiveRecord::Base.sanitize_sql_like(query.to_s)}%"
        matching_visits = @p.visits.where("guest_name ILIKE ? OR CAST(seat AS text) = ?",like,query.to_s).select(:id)
        scope = scope.where("details::text ILIKE ? OR operation ILIKE ? OR actor_id IN (?) OR details->>'visit_id' IN (?)",like,like,actor_list.select { |_,n| n.downcase.include?(query.to_s.downcase) }.keys,matching_visits.pluck(:id).map(&:to_s))
      end
      result = { from: first.iso8601,to: last.iso8601, cash: cash,staff_totals:finance.staff_totals,
        daily: daily, period_billed: by_kind.values.sum, fishing: by_kind.fetch("fishing",0), service: by_kind.fetch("service",0), event_fee: by_kind.fetch("event_fee",0), fish_invoices: by_kind.fetch("fish_sale",0),
        visits: visits.count, returning_customers: returning, known_customers: distinct, services: services,seats: seats,
        fish_summary: fish_summary, fish_sale_gross: fish.where(kind: "sell").sum(:total)-fish.where(kind: "sell").sum(:cost),
        old_debt: debt.values.sum, fish_receivable: all_fish.where(kind:"sell").sum(Arel.sql("total - cash_settled - offset_amount - invoice_amount")),
        fish_payable: all_fish.where(kind:%w[buy stock]).sum(Arel.sql("total - cash_settled - offset_amount - invoice_amount")),
        open_visits: @p.visits.where(status:"open").count, captured_at: Time.current.iso8601,
        open_debt: @p.visits.where(status: "open").includes(:lines).to_a.sum(&:balance) }
      # Snapshot is compact/immutable; large details are paginated for live reads.
      result[:managed_fish] = ExtensionPresenter.new(@p).period_summary(first,last) if ModulePolicy.on?(@p,"inventory")
      if detail
        # Exact same-length prior period and hourly arrivals (UTC storage, local UTC+7).
        days = (last-first).to_i+1
        prev_first = first-days
        prior = FinanceReport.new(@p,period: prev_first.in_time_zone(zone)...first.in_time_zone(zone)).totals
        result[:previous_cash] = {from:prev_first.iso8601,to:(first-1).iso8601,received:prior[:received],spent:prior[:cash_expense],net:prior[:cash_net]}
        result[:peak_hours] = visits.group(Arel.sql("EXTRACT(HOUR FROM started_at + INTERVAL '7 hours')")).count.sort_by { |h,n| [-n,h] }.map { |h,n| {hour:h.to_i,count:n} }
        audit_page ||= page
        events = scope.order(created_at: :desc,id: :desc).offset((audit_page-1)*audit_size).limit(audit_size).to_a
        visit_ids = events.filter_map { |e| e.details["visit_id"] }.uniq
        audit_visits = @p.visits.where(id:visit_ids).index_by(&:id)
        users = User.where(id: events.map(&:actor_id)).pluck(:id,:username).to_h
        result.merge!(page: page, audit_total: scope.count,audit_page:audit_page,audit_size:audit_size,audit_actors:actor_ids.map { |id| {id:id,name:actor_list[id]} }, audits: events.map { |e| v=audit_visits[e.details["visit_id"].to_i]; e.slice(:id,:actor_id,:operation,:details,:created_at).merge(actor: users[e.actor_id],guest:v&.guest_name,seat:e.details["seat"] || v&.seat) },
          fish_total: fish.count,fish_documents: fish.order(id: :desc).offset((page-1)*50).limit(50).map { |r| self.class.fish_row(r,settlements: true) },
          booking_total: @p.bookings.where(arrival_at: period).count,
          bookings: @p.bookings.where(arrival_at: period).order(arrival_at: :desc,id: :desc).offset((page-1)*50).limit(50).map { |r| self.class.booking_row(r) })
      end
      result
    end
  end
end
