# frozen_string_literal: true

require "digest"
require "json"
require "date"
require "time"

module ::SoraeManager
  class RuleError < StandardError; end
  class Conflict < RuleError; end

  class Operations
    MAX_MONEY = 100_000_000
    ACTIONS = %w[configure save_category save_product save_plan save_customer
      book cancel_booking receive extend add_service void_line move record_catch void_catch
      checkout cancel_visit add_expense void_expense].freeze

    def initialize(profile, actor, payload)
      @p = profile
      @actor = actor
      @data = payload
    end

    # Caller holds the profile row lock and wraps the command + audit in the same transaction.
    def execute!(operation)
      check!(ACTIONS.include?(operation), "Thao tác không hợp lệ.")
      send(operation)
    end

    private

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

    def free_seat!(number, allow_booking: false)
      check!(!@p.visits.where(seat: number, status: "open").exists?, "Ô đã có khách.")
      check!(allow_booking || !@p.bookings.where(seat: number, status: "reserved").exists?, "Ô đã đặt trước.")
    end

    def configure
      count = int("seat_count", 1, 500)
      check!(!@p.visits.where(status: "open").where("seat > ?", count).exists? &&
        !@p.bookings.where(status: "reserved").where("seat > ?", count).exists?, "Không thể giảm số ô khi vẫn có khách hoặc đặt chỗ ở ô bị bỏ.")
      @p.update!(seat_count: count, warning_minutes: int("warning_minutes", 1, 180))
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
      { plan_id: r.id, before: before, after: r.slice(:name, :minutes, :price, :active) }
    end

    def save_customer
      r = find_or_new(@p.customers)
      check!(r.persisted? || @p.customers.count < 10_000, "Tối đa 10.000 khách quen.")
      r.update!(name: str("name", 120, required: true), phone: str("phone", 40), tier: str("tier", 60),
        note: str("note", 1000), active: bool("active"))
      { customer_id: r.id }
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
      arrival = local_time("arrival_at")
      check!(arrival >= 5.minutes.ago && arrival <= 90.days.from_now, "Giờ đặt ô phải trong 90 ngày tới.")
      c = customer
      label = c&.name || str("guest_name", 120)
      check!(label.present?, "Nhập tên hoặc chọn khách quen để giữ ô.")
      r = @p.bookings.create!(seat: n, customer: c, guest_name: label, arrival_at: arrival, note: str("note", 500))
      { booking_id: r.id, seat: n }
    end

    def cancel_booking
      r = item(@p.bookings.where(status: "reserved"), "booking_id")
      r.update!(status: "cancelled")
      { booking_id: r.id, seat: r.seat, reason: str("reason", 250, required: true) }
    end

    def add_plan!(visit, plan)
      visit.lines.create!(kind: "fishing", name: plan.name, unit: "Ca", unit_price: plan.price,
        quantity: 1, source_id: plan.id, minutes: plan.minutes)
    end

    def receive
      n = seat
      booking = @p.bookings.find_by(seat: n, status: "reserved")
      expected_booking = optional_id("booking_id")
      check!(booking&.id == expected_booking, "Trạng thái đặt ô đã thay đổi. Tải lại dữ liệu.")
      free_seat!(n, allow_booking: booking.present?)
      plan = item(@p.plans.where(active: true), "plan_id")
      c = booking ? booking.customer : customer
      label = booking ? booking.guest_name : (c&.name || str("guest_name", 120))
      now = Time.current
      visit = @p.visits.create!(seat: n, initial_seat: n, customer: c, guest_name: label,
        started_at: now, ends_at: now + plan.minutes.minutes, note: str("note", 500))
      add_plan!(visit, plan)
      booking&.update!(status: "checked_in")
      { visit_id: visit.id, seat: n, plan_id: plan.id, price: plan.price }
    end

    def extend
      v = open_visit
      plan = item(@p.plans.where(active: true), "plan_id")
      # A late extension begins at the earlier scheduled end only if still within that extension.
      new_end = v.ends_at + plan.minutes.minutes
      check!(new_end > Time.current, "Ca nối vẫn đã hết giờ. Chọn ca dài hơn hoặc trả ô và nhận ca mới.")
      check!(new_end <= v.started_at + 7.days, "Một lượt câu không dài quá 7 ngày.")
      add_plan!(v, plan)
      v.update!(ends_at: new_end)
      { visit_id: v.id, plan_id: plan.id, price: plan.price, ends_at: new_end.iso8601 }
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
      row.update!(voided_at: Time.current, voided_by_id: @actor.id, void_reason: reason)
      { visit_id: v.id, line_id: row.id, reason: reason }
    end

    def move
      v = open_visit
      n = seat
      free_seat!(n)
      from = v.seat
      v.update!(seat: n)
      { visit_id: v.id, from: from, to: n }
    end

    def record_catch
      v = open_visit
      qty = int("quantity", 1, 1000)
      grams = @data["grams"].blank? ? nil : int("grams", 1, 1_000_000)
      check!(grams.nil? || qty == 1, "Cân từng con hoặc báo số lượng không cân.")
      check!(v.catches.count < 2000, "Đã đạt giới hạn báo cá cho lượt này.")
      r = v.catches.create!(quantity: qty, grams: grams, species: str("species", 80), note: str("note", 500))
      { visit_id: v.id, catch_id: r.id, quantity: qty, grams: grams }
    end

    def void_catch
      v = open_visit
      r = item(v.catches.where(voided_at: nil), "catch_id")
      reason = str("reason", 250, required: true)
      r.update!(voided_at: Time.current)
      { visit_id: v.id, catch_id: r.id, reason: reason }
    end

    def checkout
      v = open_visit
      subtotal = v.calculate_total
      check!(subtotal == int("expected_subtotal", 0, 200_000_000_000_000), "Hóa đơn đã thay đổi. Kiểm tra lại trước khi thu tiền.")
      discount = int("discount", 0, subtotal)
      method = str("payment_method", 20, required: true)
      check!(%w[cash transfer other].include?(method), "Hình thức thanh toán không hợp lệ.")
      note = str("note", 500)
      v.update!(status: "paid", closed_at: Time.current, subtotal: subtotal, discount: discount,
        paid_amount: subtotal - discount, payment_method: method, payment_note: note)
      { visit_id: v.id, seat: v.seat, amount: v.paid_amount, discount: discount, note: note, method: method }
    end

    def cancel_visit
      v = open_visit
      reason = str("reason", 250, required: true)
      v.update!(status: "cancelled", closed_at: Time.current, subtotal: v.calculate_total)
      { visit_id: v.id, seat: v.seat, reason: reason }
    end

    def add_expense
      r = @p.expenses.create!(name: str("name", 120, required: true), amount: int("amount", 1, 1_000_000_000),
        spent_at: Time.current, note: str("note", 500))
      { expense_id: r.id, amount: r.amount }
    end

    def void_expense
      r = item(@p.expenses.where(voided_at: nil), "expense_id")
      reason = str("reason", 250, required: true)
      r.update!(voided_at: Time.current)
      { expense_id: r.id, reason: reason }
    end
  end
end
