# frozen_string_literal: true
require "bigdecimal"

module ::SoraeManager
  # All writes are dispatched through Operations#execute! under the existing
  # profile lock, revision check and idempotent Event transaction.
  module BusinessOperations
    MAX_DOC = 1_000_000_000
    MAX_MONEY = 100_000_000
    def ledger_reference(kind, id)
      "sm041:#{kind}:#{id}"
    end

    def business_cash!(direction, amount, name, ref, method, note = nil, tournament_id: nil, visit_id: nil)
      return nil if amount.zero?
      check!(amount.between?(1, MAX_DOC), "Số tiền mỗi giao dịch tối đa 1 tỷ đồng.")
      if direction == "in"
        @p.incomes.create!(actor_id: @actor.id, name: name, category: "other", amount: amount, payment_method: method,
          reference: ref, tournament_id: tournament_id, received_at: Time.current, note: note)
      else
        @p.expenses.create!(actor_id: @actor.id, name: name, category: ref.start_with?("sm041:fish:") ? "fish" : "other", amount: amount, payment_method: method,
          reference: ref, tournament_id: tournament_id, visit_id: visit_id, spent_at: Time.current, note: note)
      end
    end

    def rename_pond
      name = str("name", 140, required: true)
      address = str("address", 250, required: true)
      pond = @p.pond
      before = pond.slice(:name,:address)
      pond.with_lock do
        check!(!::SoraeTournaments::Pond.where(owner_id: pond.owner_id).where.not(id: pond.id).where("lower(name) = lower(?)",name).exists?, "Tên hồ đã tồn tại.")
        pond.update!(name: name, address: address)
        # Keep historical competitions and URLs intact; update active/future snapshots.
        events = TournamentBridge.event_scope(@p).where(deleted_at: nil, status: %w[open closed running settling])
        if TournamentBridge.safe_supported?
          events.order(:id).lock.each do |t|
            snapshot = ::SoraeTournaments::Safe.snapshot(t)
            t.update_columns(pond_name: name, address: address, updated_at: Time.current)
            ::SoraeTournaments::Safe.invalidate!(t, @actor.id, snapshot)
          end
        else
          events.update_all(pond_name: name, address: address, updated_at: Time.current)
        end
      end
      { before: before, after: pond.slice(:name,:address) }
    end

    def archive_pond
      check!(@data["confirm_archive"] == true, "Xác nhận lưu trữ hồ.")
      @p.pond.with_lock do
        PondLifecycle.ensure_idle!(@p.pond, @p)
        @p.update!(archived_at: Time.current, purge_at: 15.days.from_now, archive_notice_at: nil)
      end
      { archived_at: @p.archived_at.iso8601, purge_at: @p.purge_at.iso8601 }
    end

    def restore_pond
      check!(@p.archived_at.present?, "Hồ không trong trạng thái lưu trữ.")
      @p.update!(archived_at: nil, purge_at: nil, archive_notice_at: nil)
      { restored: true }
    end

    def batch_release
      ids = @data["visit_ids"]
      check!(@data["confirm_release"] == true && ids.is_a?(Array) && ids.length.between?(1,500), "Chọn lượt và xác nhận khách đã ra về.")
      check!(ids.all? { |id| /\A\d{1,15}\z/.match?(id.to_s) } && ids.map(&:to_i).uniq.length == ids.length, "Danh sách lượt không hợp lệ.")
      rows = @p.visits.where(id: ids, status: "open").order(:id).to_a
      check!(rows.length == ids.length, "Trạng thái ô đã thay đổi.")
      # Active ordinary sessions may be released only after explicit confirmation.
      check!(rows.all? { |v| !v.tournament_links.where(released_at: nil).exists? }, "Có ô đang liên kết chương trình.")
      running = TournamentBridge.event_scope(@p).where(deleted_at: nil,status: %w[open closed running settling]).order(:id).lock.to_a.select { |t| %w[running settling].include?(t.status) }
      protected_seats = running.flat_map { |t| t.seat_assignments.booked.pluck(:seat) }.uniq
      check!(rows.none? { |v| protected_seats.include?(v.seat) }, "Có ô đang được giữ trong giải; không trả hàng loạt.")
      check!(@data["confirm_unpaid"] == true || rows.all? { |v| v.balance.zero? }, "Xác nhận giữ công nợ của các ô chưa thu đủ.")
      details = rows.map { |v| { visit_id: v.id, seat: v.seat, balance: v.balance } }
      rows.each { |v| close_visit!(v) }
      { released: details }
    end

    def close_day
      check!(@data["confirmed"] == true, "Kiểm tra và xác nhận chốt sổ.")
      day = business_date("day")
      check!(day <= Presenter.new(@p).today, "Không chốt ngày tương lai.")
      check!(!@p.day_closes.exists?(business_day: day), "Ngày này đã chốt; báo cáo cũ được giữ nguyên.")
      snapshot = BusinessReport.new(@p).data(day, day)
      if @data["opening_cash"].present? || @data["actual_cash"].present?
        opening = int("opening_cash",0,200_000_000_000_000)
        actual = int("actual_cash",0,200_000_000_000_000)
        cash = snapshot[:cash][:methods].find { |m| m[:method]=="cash" }
        expected = opening + cash[:net]
        variance = actual-expected
        snapshot[:cash_count] = {opening:opening,expected:expected,actual:actual,variance:variance,reason:str("cash_reason",500,required:variance!=0)}
      end
      r = @p.day_closes.create!(business_day: day, actor_id: @actor.id, snapshot: snapshot)
      { day_close_id: r.id, day: day.iso8601, cash_received: snapshot[:cash][:received], cash_expense: snapshot[:cash][:cash_expense] }
    end

    def business_date(key)
      raw = str(key, 10, required: true)
      check!(/\A\d{4}-\d{2}-\d{2}\z/.match?(raw), "Ngày không hợp lệ.")
      d = Date.iso8601(raw)
      check!(d.year.between?(2000,2100), "Ngày không hợp lệ.")
      d
    rescue Date::Error
      raise RuleError, "Ngày không hợp lệ."
    end

    # Only closed visits belong to old customer debt; a current fishing bill is
    # deliberately not folded into it. Positive imported debts are separate notes.
    def debt_parts(c)
      visits = @p.visits.where(customer_id: c.id, status: "released").order(:closed_at,:id).to_a.select { |v| v.balance.positive? }
      notes = @p.manual_debts.where(customer_id: c.id).where("amount > paid + waived").to_a
      (visits + notes).sort_by { |r| [r.is_a?(Visit) ? r.closed_at || r.created_at : r.created_at, r.id] }
    end

    def reduce_customer_debt!(c, amount, waive: false, reason: nil)
      remain = amount
      parts = debt_parts(c)
      check!(amount.positive? && amount <= parts.sum(&:balance), "Số tiền vượt công nợ hiện tại.")
      rows = []
      parts.each do |r|
        break unless remain.positive?
        before = r.balance
        value = [before,remain].min
        if r.is_a?(Visit)
          if waive
            r.update!(debt_waiver: r.debt_waiver + value)
          else
            collect!(r,value)
          end
          r.update!(status: "paid") if r.balance.zero?
        elsif waive
          r.update!(waived: r.waived + value)
        else
          business_cash!("in", value, "Thu nợ bổ sung: #{c.name}"[0,120], ledger_reference("debt",r.id), cash_method, reason)
          r.update!(paid: r.paid + value)
        end
        rows << { type: r.is_a?(Visit) ? "visit" : "manual", id: r.id, before: before, amount: value, after: r.balance }
        remain -= value
      end
      rows
    end

    def customer_debt_pay
      c = item(@p.customers,"customer_id")
      before = debt_parts(c).sum(&:balance)
      amount = int("amount",1,MAX_DOC)
      rows = reduce_customer_debt!(c,amount)
      { customer_id: c.id, before: before, after: before-amount, received: amount, method: cash_method, allocations: rows }
    end

    def customer_debt_adjust
      c = item(@p.customers,"customer_id")
      before = debt_parts(c).sum(&:balance)
      target = int("target",0,200_000_000_000_000)
      reason = str("reason",250,required: true)
      check!(target != before, "Công nợ không thay đổi.")
      details = if target > before
        r = @p.manual_debts.create!(customer: c, amount: target-before, reason: reason)
        [{ type: "manual", id: r.id, before: 0, after: r.amount }]
      else
        reduce_customer_debt!(c,before-target,waive: true,reason: reason)
      end
      { customer_id: c.id, before: before, after: target, reason: reason, allocations: details, received: 0 }
    end

    def save_fish_type
      r = find_or_new(@p.fish_types)
      check!(r.persisted? || @p.fish_types.count < 500, "Tối đa 500 loại cá mỗi hồ.")
      name = str("name",80,required: true)
      unique_name!(@p.fish_types,r,name)
      before = r.persisted? ? r.attributes : nil
      r.update!(name: name,buy_price: int("buy_price",0,MAX_MONEY), wholesale_price: int("wholesale_price",0,MAX_MONEY),
        retail_price: int("retail_price",0,MAX_MONEY),buy_active: bool("buy_active"))
      { fish_type_id: r.id, before: before, after: r.attributes }
    end

    def fish_grams(raw)
      check!((raw.is_a?(String) || raw.is_a?(Integer)) && /\A\d{1,6}(?:[.,]\d{1,3})?\z/.match?(raw.to_s), "Nhập kg với tối đa 3 chữ số thập phân.")
      grams = (BigDecimal(raw.to_s.tr(",", "."))*1000).to_i
      check!(grams.positive? && grams <= 1_000_000_000, "Khối lượng không hợp lệ.")
      grams
    end

    def fish_document
      kind = str("kind",20,required: true)
      check!(%w[stock buy sell adjust].include?(kind), "Loại phiếu không hợp lệ.")
      mode = str("mode",20)
      check!(kind != "sell" || %w[retail wholesale].include?(mode), "Chọn bán buôn hoặc bán lẻ.")
      check!(kind != "buy" || %w[trang lake].include?(mode), "Chọn cá nhốt tráng hoặc thả hồ.")
      check!(kind != "adjust" || %w[loss lake count_up count_down].include?(mode), "Chọn loại điều chỉnh tồn.")
      vid = optional_id("visit_id")
      v = vid && @p.visits.where(status: "open").find(vid)
      check!(!v || %w[buy sell].include?(kind), "Phiếu này không gắn ô câu.")
      rows = @data["items"]
      check!(rows.is_a?(Array) && rows.size.between?(1,50) && rows.all? { |r| r.is_a?(Hash) }, "Nhập từ 1 đến 50 dòng cá.")
      check!(rows.map { |r| r["fish_type_id"].to_s }.uniq.length == rows.length,"Không nhập trùng loại cá trong một phiếu.")
      before = []
      items = rows.map do |raw|
        check!(/\A\d{1,15}\z/.match?(raw["fish_type_id"].to_s), "Loại cá không hợp lệ.")
        f = @p.fish_types.find(raw["fish_type_id"])
        check!(kind == "adjust" || f.catalog_active?, "Loại cá đã ngừng sử dụng.")
        check!(kind != "buy" || f.buy_active?, "Loại cá đã ngừng thu mua.")
        g = fish_grams(raw["kg"])
        pr = raw["price"].to_s
        check!(/\A\d{1,9}\z/.match?(pr) && pr.to_i <= MAX_MONEY, "Đơn giá không hợp lệ.")
        pr = pr.to_i
        value = (g * pr + 500) / 1000
        count = raw["count"].presence
        check!(!count || /\A\d{1,7}\z/.match?(count.to_s), "Số con không hợp lệ.")
        cost = 0
        before << f.slice(:id,:stock_grams,:stock_cost)
        if kind == "sell" || (kind == "adjust" && mode != "count_up")
          check!(f.stock_grams >= g, "Không đủ cá #{f.name} trong tráng.")
          cost = g == f.stock_grams ? f.stock_cost : (f.stock_cost * g + f.stock_grams / 2) / f.stock_grams
          f.update!(stock_grams: f.stock_grams - g, stock_cost: f.stock_cost - cost)
        elsif (kind == "buy" && mode == "trang") || (kind == "adjust" && mode == "count_up")
          f.update!(stock_grams: f.stock_grams + g, stock_cost: f.stock_cost + value)
          cost = value
        end
        { "fish_type_id" => f.id, "name" => f.name, "grams" => g, "price" => pr, "value" => value, "count" => count&.to_i, "cost" => cost }
      end
      extra = kind == "stock" && @data["extra"].present? ? int("extra",0,MAX_DOC) : 0
      original = kind == "adjust" ? 0 : items.sum { |r| r["value"] } + extra
      total = kind == "sell" && @data["final_total"].present? ? int("final_total",0,MAX_DOC) : original
      check!(total <= MAX_DOC && original <= MAX_DOC, "Tổng phiếu tối đa 1 tỷ đồng.")
      reason = str("reason",250,required: kind == "adjust" || total != original)
      settle = str("settle",20) || "later"
      check!(%w[later cash transfer other offset invoice].include?(settle),"Hình thức thanh toán không hợp lệ.")
      check!(kind != "adjust" || settle == "later","Điều chỉnh tồn không phát sinh dòng tiền.")
      check!(settle != "offset" || (kind == "buy" && v),"Cấn trừ chỉ áp dụng cho thu mua tại ô.")
      check!(settle != "invoice" || (kind == "sell" && mode == "retail" && v),"Chỉ cộng phiếu bán lẻ vào hóa đơn ô.")
      doc = @p.fish_documents.create!(kind: kind,mode: mode,visit: v,customer_id: v&.customer_id,tournament_id: v&.tournament_links&.order(:id)&.last&.tournament_id,actor_id: @actor.id,
        items: items,extra: extra,original_total: original,total: total,cost: items.sum { |r| r["cost"] },
        party: v ? "Ô #{v.seat} · #{v.guest_name}"[0,120] : str("party",120),reason: reason,note: str("note",1000),attachment_ref: str("attachment_ref",500))
      sync_inventory_document!(doc)
      if settle == "offset"
        amt = [doc.balance,v.balance].min
        fish_settle!(doc,amt,"offset") if amt.positive?
      elsif settle == "invoice"
        check!(total <= MAX_MONEY, "Giá trị cộng vào hóa đơn tối đa 100 triệu/phiếu.")
        if total.positive?
          v.lines.create!(kind: "fish_sale",name: "Bán lẻ cá #"+doc.id.to_s,unit: "Phiếu",unit_price: total,quantity: 1,source_id: doc.id)
          doc.update!(invoice_amount: total)
          doc.settlements.create!(actor_id: @actor.id,amount: total,method: "invoice")
        end
      elsif settle != "later"
        amount = @data["paid"].present? ? int("paid",0,total) : total
        fish_settle!(doc,amount,settle) if amount.positive?
      end
      { fish_document_id: doc.id, kind: kind, total: total, original_total: original, cost: doc.cost, items: items, before: before, after: @p.fish_types.where(id: items.map { |r| r["fish_type_id"] }).map { |f| f.slice(:id,:stock_grams,:stock_cost) }, settled: total-doc.balance, reason: reason }
    end

    def fish_settle!(doc,amount,method)
      check!(amount.positive? && amount <= doc.balance,"Số tiền vượt dư nợ phiếu.")
      if method == "offset"
        check!(doc.kind == "buy" && doc.visit_id.present?, "Không thể cấn phiếu này.")
        v = @p.visits.where(status: %w[open released]).find(doc.visit_id)
        check!(amount <= v.balance, "Cấn trừ vượt số tiền khách còn phải trả.")
        v.update!(fish_credit: v.fish_credit + amount)
        v.update!(status: "paid") if v.status == "released" && v.balance.zero?
        doc.update!(offset_amount: doc.offset_amount + amount)
        doc.settlements.create!(actor_id: @actor.id,amount: amount,method: method)
      else
        check!(%w[cash transfer other].include?(method) && %w[stock buy sell].include?(doc.kind),"Hình thức thanh toán không hợp lệ.")
        direction = doc.kind == "sell" ? "in" : "out"
        label = { "sell" => "Bán cá #{doc.mode == 'retail' ? 'lẻ' : 'buôn'}", "buy" => "Thu mua cá", "stock" => "Bồi cá" }.fetch(doc.kind)
        ref = ledger_reference("fish",doc.id) + ":#{doc.settlements.count + 1}"
        cash = business_cash!(direction,amount,"#{label} ##{doc.id}",ref,method,tournament_id: doc.tournament_id,visit_id: doc.visit_id)
        doc.update!(cash_settled: doc.cash_settled + amount)
        doc.settlements.create!(actor_id: @actor.id,amount: amount,method: method,
          income_id: direction == "in" ? cash.id : nil,expense_id: direction == "out" ? cash.id : nil)
      end
    end

    def fish_settlement
      doc = item(@p.fish_documents,"document_id")
      before = doc.balance
      amount = int("amount",1,MAX_DOC)
      method = str("payment_method",20,required: true)
      fish_settle!(doc,amount,method)
      { fish_document_id: doc.id,before: before,after: doc.balance,method: method,amount: amount }
    end
  end
end
