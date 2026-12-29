# frozen_string_literal: true

module ::SoraeManager
  # Read-only history keyed by immutable visit ID, never by seat.
  class VisitHistory
    FILTERS = %w[all visit fish service payment reward].freeze
    PAGE_SIZE = 50

    def initialize(profile, visit)
      @p, @v = profile, visit
    end

    def events
      @events ||= begin
        scope = @p.events
        id = @v.id
        patterns = [{ visit_id: id }, { previous_visit_id: id }, { allocations: [{ visit_id: id }] },
                    { released: [{ visit_id: id }] }, { allocations: [{ type: "visit", id: id }] },
                    { debt_allocations: [{ type: "visit", id: id }] }]
        expense_ids = @p.expenses.where(visit_id: id).pluck(:id)
        query = patterns.map { |r| scope.where("details @> ?::jsonb", r.to_json) }.reduce(&:or)
        if expense_ids.any?
          query = query.or(scope.where("details ->> 'expense_id' IN (?)", expense_ids.map(&:to_s)))
        end
        query.order(:id).to_a
      end
    end

    def rewards
      @rewards ||= @p.expenses.where(visit_id: @v.id, category: %w[award rung gift]).order(spent_at: :desc, id: :desc).to_a
    end

    def gifts
      @gifts ||= @p.events.where(operation: "grant_visit_reward")
        .where("details @> ?::jsonb", { visit_id: @v.id, kind: "gift" }.to_json).order(id: :desc).to_a
    end

    def managed_gifts
      @managed_gifts ||= @p.reward_claims.where(visit_id: @v.id,voided_at: nil).where.not(gift_delivered_at: nil).order(id: :desc).to_a
    end

    def reward_data
      active = rewards.reject(&:voided_at)
      claims = @p.reward_claims.where(visit_id:@v.id,voided_at:nil).to_a
      pending = claims.sum(&:balance)
      { pending:pending,total: active.sum(&:amount)+pending, offset: active.sum(&:credit_amount), cash: active.sum(&:cash_amount),
        gift_count: gifts.length + managed_gifts.sum(&:quantity),
        entries: rewards.map { |r| { id: "expense-#{r.id}", name: r.name, amount: r.amount, offset: r.credit_amount,
          cash: r.cash_amount, method: r.payment_method, at: r.spent_at, note: r.note, image_ids:r.image_ids, voided: r.voided_at.present? } } +
          gifts.map { |e| { id: "gift-#{e.id}", name: e.details["name"], at: e.created_at, gift: true } } +
          managed_gifts.map { |r| { id: "managed-gift-#{r.id}", name: "#{r.quantity} × #{r.gift_name}", at: r.gift_delivered_at, gift: true } } +
          claims.select { |r| r.balance>0 || (r.gift_name.present? && !r.gift_delivered_at) }.map { |r| {id:"pending-#{r.id}",claim_id:r.id,name:r.name,at:r.created_at,amount:r.balance,pending:true,balance:r.balance,gift_name:r.gift_name,giftPending:r.gift_name.present? && !r.gift_delivered_at,visit_due:@v.balance} } }
    end

    def call(filter, page)
      rows = []
      add = lambda do |key, category, title, at, actor, detail = nil, **extra|
        rows << { id: key, category: category, title: title, at: at, actor_id: actor, detail: detail }.merge(extra)
      end
      audit = events
      # Use canonical payments, catches, lines, and expenses instead of double
      # counting their corresponding audit event. Audit adds real metadata.
      by_line, by_catch, by_expense = {}, {}, {}
      audit.each do |e|
        d = e.details
        if e.operation == "add_service"
          by_line[d["line_id"]] = e
        elsif e.operation == "add_services"
          Array(d["lines"]).each { |l| by_line[l["line_id"]] = e }
        elsif %w[record_catch managed_catch].include?(e.operation)
          by_catch[d["catch_id"]] = e
        elsif %w[add_expense grant_visit_reward settle_reward].include?(e.operation) && d["expense_id"]
          by_expense[d["expense_id"]] = e
        end
      end
      money = ->(n) { "#{n.to_i.to_s.reverse.scan(/.{1,3}/).join(',').reverse}đ" }
      titles = { "receive" => "Nhận ô", "extend" => "Nối ca", "edit_session" => "Sửa giờ câu",
        "edit_guest" => "Sửa thông tin cần thủ", "move" => "Đổi ô", "release" => "Trả ô",
        "release_unpaid" => "Trả ô chưa thu đủ", "batch_release" => "Trả ô hàng loạt",
        "checkout" => "Kết thúc lượt", "cancel_visit" => "Hủy lượt", "link_tournament" => "Liên kết giải",
        "link_history" => "Gắn lượt vào giải" }
      audit.each do |e|
        d = e.details
        if titles[e.operation]
          detail = case e.operation
          when "move" then "Ô #{d['from']} → Ô #{d['to']}"
          when "extend" then "Tiền nối ca #{money.call(d['price'])}"
          when "edit_session", "cancel_visit" then d["reason"]
          when "receive" then "Ô #{d['seat']}"
          when "release", "release_unpaid" then "Còn thu #{money.call(d['balance'])}"
          when "batch_release"
            r = Array(d["released"]).find { |item| item["visit_id"] == @v.id }
            "Còn thu #{money.call(r&.dig('balance'))}"
          when "checkout" then "Giảm giá #{money.call(d['discount'])}"
          end
          add.call("event-#{e.id}", "visit", titles[e.operation], e.created_at, e.actor_id, detail)
        elsif e.operation == "customer_debt_adjust"
          allocation = Array(d["allocations"]).find { |r| r["type"] == "visit" && r["id"] == @v.id }
          add.call("event-#{e.id}", "payment", "Điều chỉnh công nợ", e.created_at, e.actor_id, d["reason"], amount: allocation&.dig("amount")) if allocation
        elsif e.operation == "edit_catch"
          add.call("event-#{e.id}", "fish", "Đính chính báo cá", e.created_at, e.actor_id, d["reason"])
        elsif e.operation == "void_catch"
          add.call("event-#{e.id}", "fish", "Hủy báo cá", e.created_at, e.actor_id, d["reason"])
        elsif e.operation == "void_expense" && rewards.any? { |r| r.id == d["expense_id"] }
          add.call("event-#{e.id}", "reward", "Hủy khoản thưởng", e.created_at, e.actor_id, d["reason"])
        end
      end
      unless audit.any? { |e| e.operation == "receive" }
        add.call("visit-#{@v.id}", "visit", "Lượt được tạo", @v.created_at, nil)
      end
      @v.lines.where(kind: "service").each do |r|
        add.call("line-#{r.id}", "service", r.name, r.created_at, by_line[r.id]&.actor_id,
                 "#{r.quantity} × #{money.call(r.unit_price)} / #{r.unit}", amount: r.quantity * r.unit_price, voided: r.voided_at.present?)
        if r.voided_at
          add.call("line-void-#{r.id}", "service", "Hủy dịch vụ: #{r.name}", r.voided_at, r.voided_by_id, r.void_reason)
        end
      end
      @v.catches.where(live_weighing_id: nil).each do |r|
        detail = [r.species, "#{r.quantity} cá", r.grams ? "#{r.grams / 1000.0} kg" : "Chưa cân", r.note].compact.join(" · ")
        add.call("catch-#{r.id}", "fish", "Báo cá / cân cá", r.occurred_at || r.created_at, by_catch[r.id]&.actor_id, detail, voided: r.voided_at.present?)
      end
      if TournamentBridge.supported? && defined?(::SoraeTournaments::Weighing) && ::SoraeTournaments::Weighing.column_names.include?("manager_visit_id")
        ::SoraeTournaments::Weighing.where(manager_visit_id: @v.id, tournament_id: @v.tournament_links.select(:tournament_id)).each do |r|
          add.call("live-#{r.id}", "fish", "Báo cá trong giải", r.weighed_at, r.verified_by_id,
            [r.species, r.weight_grams ? "#{r.weight_grams / 1000.0} kg" : "Chưa cân", r.weigh_note].compact.join(" · "), voided: r.voided_at.present?)
        end
      end
      @p.reward_claims.where(visit_id:@v.id).each do |r|
        add.call("claim-#{r.id}","reward",{ "flip" => "Lật vợt", "rung" => "Tặng Rung", "ring" => "Thưởng khuyên" }.fetch(r.kind, "Thưởng khuyên"),r.created_at,r.actor_id,[r.name,r.gift_name,"Còn trả #{money.call(r.balance)}"].compact.join(" · "),amount:r.amount,voided:r.voided_at.present?)
      end
      audit.each do |e|
        if %w[resolve_fish void_managed_catch].include?(e.operation)
          add.call("event-#{e.id}",e.operation=="void_reward" ? "reward" : "fish",{"resolve_fish"=>"Xử lý cá","void_managed_catch"=>"Hủy báo cá","void_reward"=>"Hủy thưởng"}[e.operation],e.created_at,e.actor_id,e.details["reason"] || e.details["outcome"])
        end
        if Array(e.details["image_ids"]).any?
          add.call("proof-#{e.id}","payment","Ảnh chứng từ",e.created_at,e.actor_id,e.operation,image_ids:e.details["image_ids"])
        end
      end
      @v.payments.each do |r|
        add.call("pay-#{r.id}", "payment", "Thu tiền", r.paid_at, r.actor_id, r.note, amount: r.amount, method: r.payment_method)
      end
      @p.fish_documents.where(visit_id: @v.id).includes(:settlements).each do |r|
        add.call("fishdoc-#{r.id}", "fish", r.kind == "buy" ? "Thu mua cá" : "Bán cá", r.created_at, r.actor_id, r.note, amount: r.total)
        r.settlements.each do |settlement|
          add.call("fishsettle-#{settlement.id}", "payment", "Thanh toán phiếu cá ##{r.id}", settlement.created_at, settlement.actor_id, nil, amount: settlement.amount, method: settlement.method)
        end
      end
      rewards.each do |r|
        add.call("expense-#{r.id}", "reward", r.name, r.spent_at, by_expense[r.id]&.actor_id,
          ["Cấn #{money.call(r.credit_amount)} · Trả #{money.call(r.cash_amount)}", r.note].compact.join(" · "), amount: r.amount, method: r.payment_method, voided: r.voided_at.present?)
      end
      gifts.each { |e| add.call("gift-#{e.id}", "reward", "Quà hiện vật", e.created_at, e.actor_id, e.details["name"]) }
      managed_gifts.each { |r| add.call("managed-gift-#{r.id}","reward","Khuyên / quà hiện vật",r.gift_delivered_at,r.actor_id,"#{r.quantity} × #{r.gift_name}") }
      rows.select! { |r| r[:category] == filter } unless filter == "all"
      rows.sort_by! { |r| [r[:at] || Time.at(0), r[:id]] }
      rows.reverse!
      total = rows.length
      page = [page, [1, (total + PAGE_SIZE - 1) / PAGE_SIZE].max].min
      rows = rows.slice((page - 1) * PAGE_SIZE, PAGE_SIZE) || []
      users = User.where(id: rows.map { |r| r[:actor_id] }.compact.uniq).pluck(:id, :username).to_h
      rows.each { |r| r[:actor] = users[r[:actor_id]] }
      { visit: Presenter.new(@p).visit_row(@v), entries: rows, page: page, total: total, rewards: reward_data.except(:entries) }
    end
  end
end
