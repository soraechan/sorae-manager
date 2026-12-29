# frozen_string_literal: true
require_relative "module_policy"
module ::SoraeManager
  class ExtensionPresenter
    def initialize(p)
      @p = p
    end

    def period_summary(first,last)
      zone = Time.find_zone!(Presenter::ZONE)
      scope = @p.fish_movements.where(occurred_at: first.in_time_zone(zone)...(last+1).in_time_zone(zone))
      catches = scope.where(kind: "catch").where.not(outcome: "void")
      groups = catches.group(:fish_type_id,:unit,:outcome)
      counts = groups.count
      units = groups.sum(:units)
      unknown = groups.where(units: nil).count
      fish_counts = catches.joins("INNER JOIN sorae_manager_catches ON sorae_manager_catches.id = sorae_manager_fish_movements.catch_id")
        .group("sorae_manager_fish_movements.fish_type_id","sorae_manager_fish_movements.unit","sorae_manager_fish_movements.outcome")
        .sum("sorae_manager_catches.quantity")
      names = @p.fish_types.pluck(:id,:name).to_h
      rows = counts.map do |(id,unit,outcome),n|
        key = [id,unit,outcome]
        { fish_type_id: id,name: names[id],unit: unit,outcome: outcome,events: n,fish_count:fish_counts.fetch(key,n),units: unknown.fetch(key,0)==n ? nil : units[key],unknown: unknown.fetch(key,0) }
      end
      # Legacy / simple reports are separate from movement-backed catches.
      # Exclude every linked catch ID, including voids, to prevent double counting.
      legacy = Catch.where(visit_id: @p.visits.where.not(status:"cancelled").select(:id), voided_at:nil).where("COALESCE(occurred_at,created_at) >= ? AND COALESCE(occurred_at,created_at) < ?",first.in_time_zone(zone),(last+1).in_time_zone(zone))
        .where.not(id: @p.fish_movements.where.not(catch_id:nil).select(:catch_id))
      catalog = @p.fish_types.index_by(&:id)
      by_name = catalog.values.index_by { |f| f.name.downcase.strip }
      reported = {}
      legacy.group(:fish_type_id,:species).pluck(:fish_type_id,:species,Arel.sql("COUNT(*)"),Arel.sql("SUM(quantity)"),Arel.sql("SUM(grams)"),Arel.sql("COUNT(grams)")).each do |id,species,n,qty,grams,weighed|
        species = species.to_s.strip
        f = catalog[id] || by_name[species.downcase]
        unit = f&.tracking_unit == "head" || (!f && species.downcase.include?("trắm đen")) ? "head" : "gram"
        key = [f&.id,f&.name || species.presence || "Chưa ghi loại",unit]
        row = reported[key] ||= {fish_type_id:key[0],name:key[1],unit:unit,outcome:"reported",events:0,fish_count:0,units:nil,unknown:0}
        row[:events] += n
        row[:fish_count] += qty
        value = unit=="head" ? qty : grams
        row[:units] = (row[:units] || 0) + value if value
        row[:unknown] += n-weighed
      end
      rows.concat(reported.values)
      stocks = scope.where(kind: %w[stock document_stock transfer])
      docs = @p.fish_documents.where(id: stocks.where(kind: %w[stock document_stock]).select(:source_id))
      claims = @p.reward_claims.where(voided_at: nil,created_at: first.in_time_zone(zone)...(last+1).in_time_zone(zone))
      { from: first.iso8601,to: last.iso8601,catches: rows,stock_entries: stocks.count,stock_external_entries:stocks.where(kind:%w[stock document_stock]).count,stock_transfer_entries:stocks.where(kind:"transfer").count,
        stock_cost: docs.sum(:total),stock_paid: docs.sum(:cash_settled),
        flip_claims: claims.where(kind: "flip").sum(:quantity),ring_claims: claims.where(kind: "ring").sum(:quantity),
        reward_value: claims.sum(:amount),reward_payable: @p.reward_claims.where(voided_at: nil).sum(Arel.sql("amount-paid-credit")),
        stock_grams: stocks.sum(:weight_grams), unknown_weight: stocks.where(weight_grams: nil).count,
        stock_heads: stocks.where(unit: "head").sum(:units) }
    end

    def history(first,last,fish,page)
      zone = Time.find_zone!(Presenter::ZONE)
      scope = @p.fish_movements.where(occurred_at: first.in_time_zone(zone)...(last+1).in_time_zone(zone))
      scope = scope.where(fish_type_id: fish) if fish
      total = scope.count
      page = [page,[1,(total+99)/100].max].min
      { from: first.iso8601,to: last.iso8601,fish_type_id: fish,page: page,total: total,
        movements: scope.order(occurred_at: :desc,id: :desc).offset((page-1)*100).limit(100).map(&:attributes),
        summary: period_summary(first,last) }
    end

    def types
      totals = @p.fish_movements.group(:fish_type_id).pluck(:fish_type_id,Arel.sql("SUM(lake_delta)"),Arel.sql("SUM(trang_delta)")).to_h { |id,a,b| [id,[a,b]] }
      pending = @p.fish_movements.where(kind: "catch",outcome: "pending").group(:fish_type_id).sum(:units)
      unknown = @p.fish_movements.where(kind: "catch",outcome: "pending",units: nil).group(:fish_type_id).count
      recent = @p.fish_movements.where(kind: %w[stock document_stock transfer]).group(:fish_type_id).maximum(:occurred_at)
      @p.fish_types.order(:name).map do |f|
        lake,trang = totals.fetch(f.id,[0,0])
        f.slice(:id,:name,:tracking_unit,:inventory_ready,:low_stock,:stock_grams,:catalog_active,:catalog_group).merge(catalog_group: ModulePolicy.fish_group(@p,f),lake: lake,trang: trang,last_stock: recent[f.id],pending_units: pending.fetch(f.id,0),pending_unknown: unknown.fetch(f.id,0))
      end
    end

    def daily_log(day)
      range = Presenter.new(@p).range(day)
      scope = Catch.where(visit_id:@p.visits.where.not(status:"cancelled").select(:id),voided_at:nil)
        .joins("LEFT JOIN sorae_manager_fish_movements sm047_move ON sm047_move.catch_id=sorae_manager_catches.id AND sm047_move.kind='catch'")
        .where("COALESCE(sm047_move.occurred_at,sorae_manager_catches.occurred_at,sorae_manager_catches.created_at) >= ? AND COALESCE(sm047_move.occurred_at,sorae_manager_catches.occurred_at,sorae_manager_catches.created_at) < ?",range.begin,range.end)
      rows = scope.order(Arel.sql("COALESCE(sm047_move.occurred_at,sorae_manager_catches.occurred_at,sorae_manager_catches.created_at) DESC, sorae_manager_catches.id DESC")).limit(100).includes(:visit).to_a
      movements = @p.fish_movements.where(kind:"catch",catch_id:rows.map(&:id)).index_by(&:catch_id)
      linked = TournamentVisit.where(visit_id:rows.map(&:visit_id)).pluck(:visit_id).to_set
      photos = Hash.new { |h,k| h[k]=[] }
      @p.events.where(operation:%w[record_catch managed_catch edit_catch quick_reward]).where("details->>'catch_id' IN (?)",rows.map { |c| c.id.to_s }).where("details ? 'image_ids'").order(:id).each do |e|
        photos[e.details["catch_id"].to_i].concat(Array(e.details["image_ids"]))
      end
      group_counts = Hash.new(0)
      scope.group("sorae_manager_catches.species").sum("sorae_manager_catches.quantity").each { |name,n| group_counts[name.presence || "Chưa ghi loại"] += n }
      groups = group_counts.map { |name,n| {name:name,quantity:n} }
      {total:scope.count, groups:groups, rows:rows.map { |c| m=movements[c.id]; {id:c.id,visit_id:c.visit_id,seat:c.reported_seat || c.visit.seat,guest:c.visit.guest_name,fish_type_id:c.fish_type_id,note:c.note,editable:!linked.include?(c.visit_id),image_ids:photos[c.id].uniq.last(6),species:c.species,quantity:c.quantity,grams:m&.weight_grams || c.grams,outcome:m&.outcome,at:m&.occurred_at || c.occurred_at || c.created_at} }}
    end

    def data(actor)
      enabled = ModulePolicy.settings(@p)
      owner = ModulePolicy.owner?(@p,actor)
      members = owner ? @p.members.order(:id).to_a : []
      usernames = ::User.where(id: members.map(&:user_id)).pluck(:id,:username).to_h
      movements = @p.fish_movements.order(occurred_at: :desc,id: :desc).limit(100).to_a
      pending = @p.fish_movements.where(kind: "catch",outcome: "pending").order(id: :desc).limit(100).to_a
      claims = @p.reward_claims.order(id: :desc).limit(100).to_a
      open_claims = @p.reward_claims.where(voided_at: nil).where("amount > paid + credit OR (gift_name IS NOT NULL AND gift_delivered_at IS NULL)").order(id: :desc).limit(100).to_a
      claim_visits = @p.visits.where(id: (open_claims+claims).map(&:visit_id)).index_by(&:id)
      due_by_visit = claim_visits.transform_values { |v| v.balance }
      today = Presenter.new(@p).today
      ring_lake = @p.ring_movements.group(:reward_rule_id).sum(:lake_delta)
      ring_store = @p.ring_movements.group(:reward_rule_id).sum(:store_delta)
      ring_awarded = @p.reward_claims.where(kind:"ring",voided_at:nil).group(:reward_rule_id).sum(:quantity)
      rules = @p.reward_rules.order(priority: :desc,id: :desc).map do |r|
        r.attributes.merge("ring_lake"=>ring_lake.fetch(r.id,0),"ring_store"=>ring_store.fetch(r.id,0),"ring_awarded"=>ring_awarded.fetch(r.id,0))
      end
      { release: "0.4.9.1", owner: owner, permissions: owner ? [] : ModulePolicy.permissions(@p,actor), enabled: enabled,
        nav: ModulePolicy.order(@p,"nav",ModulePolicy::NAV),quick: ModulePolicy.order(@p,"quick",ModulePolicy::QUICK),
        hidden_nav: ModulePolicy.hidden_nav(@p), overview_mode: ModulePolicy.overview_mode(@p),
        hidden_quick: ModulePolicy.hidden_quick(@p),
        levels: owner ? ModulePolicy.levels : {},
        members: members.map { |r| r.slice(:id,:user_id,:permissions).merge(username: usernames[r.user_id],level:ModulePolicy.level_for(r.permissions)) },
        staff_actions: owner ? ModulePolicy::STAFF_ACTIONS : [],
        types: types, movements: (pending+movements).uniq(&:id).map(&:attributes),
        movement_total: @p.fish_movements.count,
        fish_groups: ModulePolicy.fish_groups(@p),
        rules: rules,
        ring_history: @p.ring_movements.order(id: :desc).limit(100).map(&:attributes),
        claims: (open_claims+claims).uniq(&:id).map { |r| r.attributes.merge("balance"=>r.balance,"visit_due"=>due_by_visit.fetch(r.visit_id,0),"seat"=>claim_visits[r.visit_id]&.seat,"guest"=>claim_visits[r.visit_id]&.guest_name) },
        reward_payable: @p.reward_claims.where(voided_at: nil).sum(Arel.sql("amount-paid-credit")),
        gift_pending: @p.reward_claims.where(voided_at: nil,gift_delivered_at: nil).where.not(gift_name: nil).count,
        dashboard_order: ModulePolicy.order(@p,"dashboard_order",%w[operations finance fish alerts]),
        dashboard_hidden:Array(@p.module_settings["dashboard_hidden"]),
        dashboard_finance: FinanceReport.new(@p,period:Presenter.new(@p).range(today)).totals,
        today_visits:@p.visits.where.not(status:"cancelled").where(started_at:Presenter.new(@p).range(today)).count,
        daily_log:daily_log(today),today: period_summary(today,today) }
    end

    # Deliberately independent allowlisted projection. Never build and redact
    # the full report: a limited worker must not receive financial/customer data.
    def limited(actor)
      perms = ModulePolicy.permissions(@p,actor)
      operational = perms.include?("operational_read")
      cash = perms.include?("pay")
      visits = @p.visits.where(status: "open").where.not(id: TournamentVisit.where(visit_id: @p.visits.select(:id)).select(:visit_id)).order(:seat)
      data = { pond: Presenter.pond_row(@p.pond,@p.id).merge(archived_at: @p.archived_at),
        profile: @p.slice(:id,:seat_count,:warning_minutes,:revision,:archived_at),
        now: Time.current.iso8601, staff_limited: true,
        visits: visits.map { |v| cash ? Presenter.new(@p).visit_row(v).slice(:id,:seat,:started_at,:ends_at,:balance,:subtotal,:paid_amount,:award_credit,:deposit_credit,:fish_credit,:debt_waiver,:discount,:status,:fish_count) : v.slice(:id,:seat,:started_at,:ends_at) },
        operational_staff: operational, cash_staff: cash,
        bookings: [], extension: { release: "0.4.9.1", owner: false,permissions: perms,enabled: ModulePolicy.settings(@p),
          hidden_nav: ModulePolicy.hidden_nav(@p), overview_mode: ModulePolicy.overview_mode(@p),
        hidden_quick: ModulePolicy.hidden_quick(@p), quick:ModulePolicy.order(@p,"quick",ModulePolicy::QUICK),
          types: @p.fish_types.where(catalog_active:true).order(:name).map { |f| f.slice(:id,:name,:tracking_unit,:inventory_ready,:catalog_active,:catalog_group) } } }
      if operational
        data.merge!(bookings: @p.bookings.where(status:"reserved",ends_at:nil,tournament_id:nil).map { |b| b.slice(:id,:seat,:arrival_at) }, plans: Presenter.new(@p).plan_rows, customers: [],
          categories: @p.categories.where(active:true).map { |r| r.slice(:id,:name,:active) },
          products: @p.products.where(active:true).map { |r| r.slice(:id,:category_id,:name,:unit,:price,:active) })
      end
      data
    end
  end
end
