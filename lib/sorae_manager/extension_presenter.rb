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
      names = @p.fish_types.pluck(:id,:name).to_h
      rows = counts.map do |(id,unit,outcome),n|
        key = [id,unit,outcome]
        { fish_type_id: id,name: names[id],unit: unit,outcome: outcome,events: n,units: unknown.fetch(key,0)==n ? nil : units[key],unknown: unknown.fetch(key,0) }
      end
      stocks = scope.where(kind: %w[stock document_stock transfer])
      docs = @p.fish_documents.where(id: stocks.where(kind: %w[stock document_stock]).select(:source_id))
      claims = @p.reward_claims.where(voided_at: nil,created_at: first.in_time_zone(zone)...(last+1).in_time_zone(zone))
      { from: first.iso8601,to: last.iso8601,catches: rows,stock_entries: stocks.count,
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
        f.slice(:id,:name,:tracking_unit,:inventory_ready,:low_stock,:stock_grams).merge(lake: lake,trang: trang,last_stock: recent[f.id],pending_units: pending.fetch(f.id,0),pending_unknown: unknown.fetch(f.id,0))
      end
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
      { release: "0.4.4.1", owner: owner, permissions: owner ? [] : ModulePolicy.permissions(@p,actor), enabled: enabled,
        nav: ModulePolicy.order(@p,"nav",ModulePolicy::NAV),quick: ModulePolicy.order(@p,"quick",ModulePolicy::QUICK),
        members: members.map { |r| r.slice(:id,:user_id,:permissions).merge(username: usernames[r.user_id]) },
        staff_actions: owner ? ModulePolicy::STAFF_ACTIONS : [],
        types: types, movements: (pending+movements).uniq(&:id).map(&:attributes),
        movement_total: @p.fish_movements.count,
        rules: @p.reward_rules.order(priority: :desc,id: :desc).map(&:attributes),
        claims: (open_claims+claims).uniq(&:id).map { |r| r.attributes.merge("balance"=>r.balance,"visit_due"=>due_by_visit.fetch(r.visit_id,0)) },
        reward_payable: @p.reward_claims.where(voided_at: nil).sum(Arel.sql("amount-paid-credit")),
        gift_pending: @p.reward_claims.where(voided_at: nil,gift_delivered_at: nil).where.not(gift_name: nil).count,
        today: period_summary(today,today) }
    end

    # Deliberately independent allowlisted projection. Never build and redact
    # the full report: a limited worker must not receive financial/customer data.
    def limited(actor)
      perms = ModulePolicy.permissions(@p,actor)
      { pond: Presenter.pond_row(@p.pond,@p.id).merge(archived_at: @p.archived_at),
        profile: @p.slice(:id,:seat_count,:warning_minutes,:revision,:archived_at),
        now: Time.current.iso8601, staff_limited: true,
        visits: @p.visits.where(status: "open").where.not(id: TournamentVisit.where(visit_id: @p.visits.select(:id)).select(:visit_id)).order(:seat).map { |v| v.slice(:id,:seat,:started_at,:ends_at) },
        bookings: [], extension: { release: "0.4.4.1", owner: false,permissions: perms,enabled: ModulePolicy.settings(@p),
          types: @p.fish_types.where(inventory_ready: true).order(:name).map { |f| f.slice(:id,:name,:tracking_unit,:inventory_ready) } } }
    end
  end
end
