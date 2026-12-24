# frozen_string_literal: true

require "date"

module ::SoraeManager
  class Presenter
    ZONE = "Asia/Ho_Chi_Minh"
    PAGE_SIZE = 50

    def self.pond_row(pond, profile_id = nil)
      { id: pond.id, name: pond.name, address: pond.address, slug: pond.slug, configured: profile_id.present? }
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

    def visit_row(v, line_rows: true)
      lines = v.lines.to_a
      catches = v.catches.to_a
      active = lines.reject(&:voided_at)
      fee = active.select { |l| l.kind == "fishing" }.sum { |l| l.unit_price * l.quantity }
      service = active.select { |l| l.kind == "service" }.sum { |l| l.unit_price * l.quantity }
      {
        id: v.id, seat: v.seat, initial_seat: v.initial_seat, customer_id: v.customer_id,
        guest_name: v.guest_name, started_at: v.started_at.iso8601, ends_at: v.ends_at.iso8601,
        closed_at: v.closed_at&.iso8601, status: v.status, note: v.note, fee: fee, service: service,
        subtotal: fee + service, paid_amount: v.paid_amount, discount: v.discount, payment_method: v.payment_method, payment_note: v.payment_note,
        fish_count: catches.reject(&:voided_at).sum(&:quantity),
        lines: line_rows ? lines.map { |l| l.slice(:id, :kind, :name, :category_name, :unit, :unit_price, :quantity, :minutes, :voided_at, :void_reason) } : [],
        catches: line_rows ? catches.map { |r| r.slice(:id, :quantity, :grams, :species, :note, :voided_at) } : [],
      }
    end

    def state
      visits = @p.visits.where(status: "open").includes(:lines, :catches).order(:seat).map { |v| visit_row(v) }
      stats = @p.visits.where(status: "paid").group(:customer_id).sum(:paid_amount)
      counts = @p.visits.where(status: "paid").group(:customer_id).count
      dates = @p.visits.where(status: "paid").group(:customer_id).maximum(:closed_at)
      events = ::SoraeTournaments::Tournament.where(pond_id: @p.pond_id, owner_id: @p.pond.owner_id, deleted_at: nil)
        .order(starts_at: :desc).limit(20).map { |t| t.slice(:id, :title, :status, :program_kind, :public_slug, :starts_at, :ends_at) }
      {
        pond: self.class.pond_row(@p.pond, @p.id),
        profile: @p.slice(:id, :seat_count, :warning_minutes, :revision),
        now: Time.current.iso8601,
        categories: @p.categories.order(:name).map { |r| r.slice(:id, :name, :active) },
        products: @p.products.order(:name).map { |r| r.slice(:id, :category_id, :name, :unit, :price, :active) },
        plans: @p.plans.order(:minutes, :id).map { |r| r.slice(:id, :name, :minutes, :price, :active) },
        customers: @p.customers.order(:name, :id).map do |r|
          r.slice(:id, :name, :phone, :tier, :note, :active).merge(
            visits: counts.fetch(r.id, 0), spent: stats.fetch(r.id, 0), last_visit: dates[r.id]&.iso8601)
        end,
        visits: visits,
        bookings: @p.bookings.where(status: "reserved").order(:seat).map { |r| r.slice(:id, :seat, :customer_id, :guest_name, :arrival_at, :note) },
        summary: totals(today).merge(unpaid: visits.sum { |r| r[:subtotal] }, occupied: visits.length),
        live_events: events,
      }
    end

    def totals(day)
      period = range(day)
      paid = @p.visits.where(status: "paid", closed_at: period)
      fee = Line.where(visit_id: paid.select(:id), kind: "fishing", voided_at: nil).sum("unit_price * quantity")
      service = Line.where(visit_id: paid.select(:id), kind: "service", voided_at: nil).sum("unit_price * quantity")
      expenses = @p.expenses.where(spent_at: period, voided_at: nil).sum(:amount)
      { date: day.iso8601, paid: paid.sum(:paid_amount), fee: fee, service: service, discount: paid.sum(:discount),
        receipt_count: paid.count, expenses: expenses, cash: paid.where(payment_method: "cash").sum(:paid_amount),
        transfer: paid.where(payment_method: "transfer").sum(:paid_amount), other: paid.where(payment_method: "other").sum(:paid_amount) }
    end

    def customer_history(customer, page)
      visits = @p.visits.where(customer_id: customer.id).order(started_at: :desc, id: :desc)
      paid = visits.where(status: "paid")
      { customer: customer.slice(:id, :name), total: visits.count, page: page,
        paid: paid.sum(:paid_amount), paid_count: paid.count,
        visits: visits.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).includes(:lines, :catches).map { |v| visit_row(v, line_rows: false) } }
    end

    def export_rows(day)
      period = range(day)
      summary = totals(day)
      receipts = @p.visits.where(status: %w[paid cancelled], closed_at: period)
      expenses = @p.expenses.where(spent_at: period)
      raise RuleError, "Quá 10.000 bản ghi trong ngày; dùng báo cáo phân trang." if receipts.count + expenses.count > 10_000
      rows = [["Ngày", day.iso8601], ["Đã thu", summary[:paid]], ["Tiền câu trước giảm", summary[:fee]],
        ["Dịch vụ trước giảm", summary[:service]], ["Giảm giá", summary[:discount]], ["Chi phí đã ghi", summary[:expenses]],
        ["Thu trừ chi đã ghi (không phải lợi nhuận kế toán)", summary[:paid] - summary[:expenses]], [],
        ["Loại", "Mã", "Ô", "Tên khách / nội dung", "Giờ VN", "Trạng thái", "Tiền câu", "Dịch vụ", "Giảm", "Đã thu", "Hình thức", "Chi phí"]]
      receipts.includes(:lines, :catches).find_each do |v|
        r = visit_row(v, line_rows: false)
        rows << ["Lượt câu", v.id, v.seat, v.guest_name, v.closed_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"),
          v.status, r[:fee], r[:service], v.discount, v.paid_amount, v.payment_method, nil]
      end
      expenses.find_each do |e|
        rows << ["Chi phí", e.id, nil, e.name, e.spent_at.in_time_zone(ZONE).strftime("%Y-%m-%d %H:%M"),
          e.voided_at ? "cancelled" : "recorded", nil, nil, nil, nil, nil, e.voided_at ? 0 : e.amount]
      end
      rows
    end

    def report(day, page, expense_page, audit_page)
      period = range(day)
      scope = @p.visits.where(status: %w[paid cancelled], closed_at: period).order(closed_at: :desc, id: :desc)
      expense_scope = @p.expenses.where(spent_at: period).order(spent_at: :desc, id: :desc)
      audits = @p.events.where(created_at: period).order(id: :desc)
      {
        summary: totals(day), page: page, total: scope.count,
        receipts: scope.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE).includes(:lines, :catches).map { |v| visit_row(v) },
        expense_page: expense_page, expense_total: expense_scope.count,
        expenses: expense_scope.offset((expense_page - 1) * PAGE_SIZE).limit(PAGE_SIZE).map { |r| r.slice(:id, :name, :amount, :spent_at, :note, :voided_at) },
        audit_page: audit_page, audit_total: audits.count,
        audit: audits.offset((audit_page - 1) * PAGE_SIZE).limit(PAGE_SIZE).map { |r| r.slice(:id, :actor_id, :operation, :details, :created_at) },
      }
    end
  end
end
