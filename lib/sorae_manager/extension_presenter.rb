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

    # Read-only unified journal. Live weighings are canonical; Manager reward
    # shadow catches linked to them must never be counted a second time.
    def daily_log(day, species: nil, seat: nil, weighed: nil, page: 1)
      range = Presenter.new(@p).range(day)
      db = Catch.connection
      c = "sorae_manager_catches"
      at = "COALESCE(sm047_move.occurred_at,#{c}.occurred_at,#{c}.created_at)"
      live_ready = TournamentBridge.supported? && defined?(::SoraeTournaments::Weighing) &&
        ::SoraeTournaments::Weighing.column_names.include?("manager_visit_id")
      scope = Catch.joins(:visit).where(visit_id:@p.visits.where.not(status:"cancelled").select(:id),voided_at:nil)
        .joins("LEFT JOIN LATERAL (SELECT occurred_at,weight_grams,outcome FROM sorae_manager_fish_movements WHERE catch_id=#{c}.id AND profile_id=#{@p.id.to_i} AND kind='catch' ORDER BY id DESC LIMIT 1) sm047_move ON TRUE")
        .where("#{at} >= ? AND #{at} < ?",range.begin,range.end)
      scope = scope.where(live_weighing_id:nil) if live_ready
      manager = scope.select(Arel.sql("'manager' AS source, #{c}.id AS record_id, #{c}.visit_id, COALESCE(#{c}.reported_seat,sorae_manager_visits.seat) AS seat, COALESCE(NULLIF(#{c}.reported_guest,''),sorae_manager_visits.guest_name) AS guest, #{c}.fish_type_id, #{c}.note, COALESCE(NULLIF(#{c}.species,''),'Chưa ghi loại') AS species, #{c}.quantity, COALESCE(sm047_move.weight_grams,#{c}.grams) AS grams, sm047_move.outcome, #{at} AS event_at, NULL::bigint AS tournament_id, NULL::bigint AS photo_upload_id"))
      queries = [manager.to_sql]
      if live_ready
        w = ::SoraeTournaments::Weighing.table_name
        time = "COALESCE(#{w}.caught_at,#{w}.weighed_at)"
        live = ::SoraeTournaments::Weighing.valid_records
          .where(tournament_id: ::SoraeTournaments::Tournament.where(pond_id:@p.pond_id,deleted_at:nil).select(:id))
          .joins("LEFT JOIN sorae_manager_visits sm_live_visit ON sm_live_visit.id=#{w}.manager_visit_id AND sm_live_visit.profile_id=#{@p.id.to_i} AND sm_live_visit.status<>'cancelled'")
          .where("#{time} >= ? AND #{time} < ?",range.begin,range.end)
          .select(Arel.sql("'live' AS source, #{w}.id AS record_id, sm_live_visit.id AS visit_id, #{w}.seat, sm_live_visit.guest_name AS guest, NULL::bigint AS fish_type_id, #{w}.weigh_note AS note, CASE WHEN #{w}.species IS NULL OR #{w}.species IN ('','Chưa ghi loại cá') THEN 'Chưa ghi loại' ELSE #{w}.species END AS species, 1 AS quantity, #{w}.weight_grams AS grams, NULL::text AS outcome, #{time} AS event_at, #{w}.tournament_id, #{w}.photo_upload_id"))
        queries << live.to_sql
      end
      base = "(#{queries.join(' UNION ALL ')}) AS journal"
      conditions = []
      conditions << "seat=#{seat.to_i}" if seat
      conditions << "grams IS NOT NULL" if weighed == "yes"
      conditions << "grams IS NULL" if weighed == "no"
      filtered = conditions.empty? ? base : "(SELECT * FROM #{base} WHERE #{conditions.join(' AND ')}) AS journal"
      groups = db.select_all("SELECT species AS name,SUM(quantity) AS quantity FROM #{filtered} GROUP BY species ORDER BY species").to_a.map { |r| r.merge("quantity"=>r["quantity"].to_i) }
      filtered = "(SELECT * FROM #{filtered} WHERE species=#{db.quote(species)}) AS journal" if species
      summary = db.select_one("SELECT COUNT(*) AS total, COALESCE(SUM(quantity),0) AS fish_count, COALESCE(SUM(grams),0) AS grams, COUNT(DISTINCT seat) AS seats, COALESCE(SUM(CASE WHEN grams IS NULL THEN quantity ELSE 0 END),0) AS unweighed FROM #{filtered}")
      total = summary["total"].to_i
      page = page.to_i.clamp(1,[1,(total+49)/50].max)
      rows = db.select_all("SELECT * FROM #{filtered} ORDER BY event_at DESC,source,record_id DESC LIMIT 50 OFFSET #{(page-1)*50}").to_a
      manager_ids = rows.select { |r| r["source"]=="manager" }.map { |r| r["record_id"] }
      live_ids = rows.select { |r| r["source"]=="live" }.map { |r| r["record_id"] }
      shadows = Catch.where(visit_id:@p.visits.select(:id),live_weighing_id:live_ids,voided_at:nil).pluck(:live_weighing_id,:id).to_h
      linked = TournamentVisit.where(visit_id:rows.map { |r| r["visit_id"] }.compact).pluck(:visit_id).to_set
      photos = Hash.new { |h,k| h[k]=[] }
      ids = (manager_ids+shadows.values).map(&:to_s)
      @p.events.where(operation:%w[record_catch managed_catch edit_catch quick_reward]).where("details->>'catch_id' IN (?)",ids).where("details ? 'image_ids'").order(:id).each do |e|
        photos[e.details["catch_id"].to_i].concat(Array(e.details["image_ids"]))
      end if ids.any?
      uploads = ::Upload.where(id:rows.map { |r| r["photo_upload_id"] }.compact).index_by(&:id)
      programs = live_ready ? ::SoraeTournaments::Tournament.where(pond_id:@p.pond_id,deleted_at:nil,id:rows.map { |r| r["tournament_id"] }.compact).pluck(:id,:public_slug,:title).to_h { |id,slug,title| [id,{slug:slug,title:title}] } : {}
      # SQL timestamps are UTC in Discourse; serialize explicitly rather than
      # relying on the driver's timestamp-without-timezone representation.
      presenter = Presenter.new(@p)
      visits = @p.visits.where(id: rows.map { |r| r["visit_id"] }.compact).index_by(&:id)
      result = rows.map do |r|
        live = r["source"]=="live"
        id = r["record_id"].to_i
        upload = uploads[r["photo_upload_id"]]
        time = r["event_at"]
        { id:live ? "live:#{id}" : id, source:r["source"], visit_id:r["visit_id"], seat:r["seat"], guest:r["guest"], session_ca:presenter.session_ca(visits[r["visit_id"]],r["seat"],r["tournament_id"]),
          fish_type_id:r["fish_type_id"], note:r["note"], editable:!live && !linked.include?(r["visit_id"]),
          image_ids:photos[live ? shadows[id] : id].uniq.last(6), photo_url:(Discourse.store.cdn_url(upload.url) if upload && !upload.secure?),
          species:r["species"], quantity:r["quantity"], grams:r["grams"], outcome:r["outcome"],
          at:time.respond_to?(:utc) ? time.utc.iso8601 : Time.find_zone!("UTC").parse(time.to_s).utc.iso8601,
          tournament_id:r["tournament_id"], tournament_slug:programs.dig(r["tournament_id"],:slug),
          tournament_title:programs.dig(r["tournament_id"],:title) }
      end
      summary.symbolize_keys.transform_values(&:to_i).merge(day:day.iso8601, page:page, groups:groups, rows:result)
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
      { release: "0.4.22", owner: owner, permissions: owner ? [] : ModulePolicy.permissions(@p,actor), enabled: enabled,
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
        service_usage: Line.where(visit_id:@p.visits.where.not(status:"cancelled").select(:id),kind:"service",voided_at:nil).where("created_at >= ?",30.days.ago).where.not(source_id:nil).group(:source_id).sum(:quantity),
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
        bookings: [], extension: { release: "0.4.22", owner: false,permissions: perms,enabled: ModulePolicy.settings(@p),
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
