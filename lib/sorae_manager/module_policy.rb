# frozen_string_literal: true
module ::SoraeManager
  module ModulePolicy
    # Existing features are on by default, optional new modules off.
    DEFAULTS = {
      "services"=>true, "customers"=>true, "reports"=>true, "finance"=>true,
      "live"=>true, "fish"=>true, "business"=>true, "booking"=>true,
      "bulk"=>true, "close"=>true, "catch"=>true, "extend"=>true,
      "move"=>true, "edit_session"=>true, "reward"=>true, "debt"=>true,
      "inventory"=>false, "flip"=>false, "ring"=>false, "overview"=>false
    }.freeze
    NAV = %w[seats services customers reports finance settings live fish business inventory].freeze
    QUICK = %w[report weigh service extend move edit pay release buy sell history reward flip ring].freeze
    NAV_CORE = %w[seats settings].freeze
    QUICK_CORE = %w[pay release history].freeze
    STAFF_LEVELS = {
      "1"=>{label: "Báo cá", permissions: %w[record_catch managed_catch]},
      "2"=>{label: "Điều hành ô", permissions: %w[operational_read receive extend move edit_session add_service add_services record_catch managed_catch]},
      "3"=>{label: "Thu ngân", permissions: %w[operational_read receive extend move edit_session add_service add_services record_catch managed_catch pay release release_unpaid checkout]},
      "4"=>{label: "Quản lý vận hành & tài chính", permissions: %w[full_read book book_calendar move_booking cancel_booking receive extend edit_session edit_guest add_service add_services void_line move record_catch void_catch checkout pay release cancel_visit add_expense add_income batch_release release_unpaid batch_pay close_day customer_debt_pay save_customer fish_document fish_settlement grant_visit_reward managed_catch resolve_fish inventory_stock claim_reward settle_reward]},
      "5"=>{label: "Quản lý toàn bộ nghiệp vụ", permissions: nil}
    }.freeze
    def self.levels
      STAFF_LEVELS.transform_values { |r| r.merge(permissions: r[:permissions] || (STAFF_ACTIONS + ["full_read"])) }
    end
    def self.level_for(perms)
      levels.find { |_,r| r[:permissions].sort == perms.sort }&.first || "custom"
    end
    FISH_GROUPS = [
      {"id"=>"black","name"=>"Trắm đen","color"=>"purple"},
      {"id"=>"carp","name"=>"Cá chép","color"=>"blue"},
      {"id"=>"grass","name"=>"Trắm cỏ","color"=>"green"},
      {"id"=>"other","name"=>"Loại khác","color"=>"gray"}
    ].freeze
    def self.fish_groups(p)
      (p.module_settings || {}).fetch("fish_groups", FISH_GROUPS).deep_dup
    end
    def self.fish_group(p, fish)
      return fish.catalog_group if fish.catalog_group.present?
      name = fish.name.to_s.downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").tr("đ","d")
      candidate = name.include?("tram den") ? "black" : name.include?("tram co") ? "grass" : name.include?("chep") ? "carp" : "other"
      fish_groups(p).any? { |g| g["id"] == candidate } ? candidate : nil
    end
    def self.hidden_nav(p)
      Array((p.module_settings || {})["hidden_nav"]) & (NAV - NAV_CORE)
    end
    def self.overview_mode(p)
      mode = (p.module_settings || {})["overview_mode"]
      %w[auto always compact].include?(mode) ? mode : "auto"
    end
    def self.hidden_quick(p)
      Array((p.module_settings || {})["hidden_quick"]) & (QUICK - QUICK_CORE)
    end
    ACTION_MODULE = {
      "save_category"=>"services", "save_product"=>"services", "add_service"=>"services", "add_services"=>"services",
      "save_customer"=>"customers", "book"=>"booking", "book_calendar"=>"booking", "move_booking"=>"booking",
      "batch_release"=>"bulk", "close_day"=>"close", "record_catch"=>"catch", "edit_catch"=>"catch", "managed_catch"=>"catch",
      "extend"=>"extend", "move"=>"move", "edit_session"=>"edit_session", "grant_visit_reward"=>"reward",
      "customer_debt_adjust"=>"debt", "save_fish_type"=>"fish", "fish_document"=>"fish",
      "receive_competition_batch"=>"live", "link_tournament"=>"live", "link_history"=>"live", "save_program_finance"=>"live",
      "inventory_type"=>"inventory", "inventory_reconcile"=>"inventory", "inventory_stock"=>"inventory"
    }.freeze
    OWNER_ONLY = %w[configure rename_pond archive_pond restore_pond save_modules order_modules save_layout save_overview_mode save_dashboard delete_customer save_quick_visibility save_fish_catalog save_fish_group delete_fish_group order_fish_group delete_fish_catalog save_plan_group delete_plan_group delete_plan order_plan ring_stock delete_reward_rule save_member remove_member
      save_reward_rule inventory_type inventory_reconcile save_plan save_category save_product save_fish_type
      link_tournament link_history save_program_finance receive_competition_batch receive_seats_batch save_seat_locks].freeze
    STAFF_ACTIONS = %w[book book_calendar move_booking cancel_booking receive extend edit_session edit_guest add_service add_services
      void_line move record_catch void_catch checkout pay release cancel_visit add_expense void_expense add_income void_income
      batch_release release_unpaid batch_pay close_day customer_debt_pay customer_debt_adjust save_customer fish_document fish_settlement
      grant_visit_reward managed_catch resolve_fish void_managed_catch inventory_stock claim_reward settle_reward void_reward quick_reward].freeze
    LIMITED = %w[record_catch managed_catch].freeze

    def self.settings(p)
      DEFAULTS.merge((p.module_settings || {}).fetch("enabled", {}).slice(*DEFAULTS.keys))
    end

    def self.on?(p, key)
      settings(p).fetch(key, true)
    end

    def self.order(p, name, allowed)
      stored = Array((p.module_settings || {})[name]) & allowed
      stored + (allowed - stored)
    end

    def self.check_command!(p, op, data)
      key = ACTION_MODULE[op]
      raise RuleError, "Chức năng này đã tắt trong Thiết lập." if key && !on?(p,key)
      if op == "managed_catch" && !on?(p,"inventory")
        raise RuleError, "Bật quản lý tồn cá trước khi sử dụng."
      end
      if !on?(p,"debt") && %w[release_unpaid release batch_release].include?(op)
        ids = op=="batch_release" ? Array(data["visit_ids"]) : [data["visit_id"]]
        raise RuleError, "Tạo công nợ đang tắt; thu đủ tiền trước khi trả ô." if p.visits.where(id: ids,status: "open").any? { |v| v.balance.positive? }
      end
      if op == "receive" || op == "book" || op == "book_calendar"
        raise RuleError, "Liên kết giải đã tắt." if data["tournament_id"].present? && !on?(p,"live")
        raise RuleError, "Khách quen đã tắt." if data["customer_id"].present? && !on?(p,"customers") && op != "receive"
      end
    end

    def self.owner?(p, actor)
      ::SoraeManager.owner_allowed?(actor) && (actor.admin? || p.pond.owner_id == actor.id)
    end

    def self.member(p, actor)
      p.members.find_by(user_id: actor.id)
    end

    def self.permissions(p, actor)
      member(p,actor)&.permissions || []
    end

    def self.full_read?(p, actor)
      owner?(p,actor) || permissions(p,actor).include?("full_read")
    end

    def self.check_staff!(p, actor, op, data)
      return if owner?(p,actor)
      raise Discourse::InvalidAccess if OWNER_ONLY.include?(op)
      perms = permissions(p,actor)
      if op == "edit_catch"
        raise Discourse::InvalidAccess unless perms.include?("full_read") && perms.include?("record_catch")
        return
      end
      if op == "quick_reward"
        raise Discourse::InvalidAccess unless perms.include?("full_read") && %w[managed_catch claim_reward].all? { |k| perms.include?(k) }
        raise Discourse::InvalidAccess if (data["method"] != "later" || data["deliver"] == true) && !perms.include?("settle_reward")
        raise Discourse::InvalidAccess if p.visits.where(id:data["visit_id"]).joins(:tournament_links).exists?
        return
      end
      raise Discourse::InvalidAccess unless STAFF_ACTIONS.include?(op) && perms.include?(op) && (perms.include?("full_read") || LIMITED.include?(op) || (perms.include?("operational_read") && STAFF_LEVELS["3"][:permissions].include?(op)))
      if perms.include?("operational_read") && !perms.include?("full_read")
        raise Discourse::InvalidAccess if data["customer_id"].present? || data["old_debt_amount"].to_i.positive?
        raise Discourse::InvalidAccess if data["visit_id"].present? && !p.visits.where(status: "open", id: data["visit_id"]).exists?
      end
      # Manager delegation must never implicitly delegate Live control.
      raise Discourse::InvalidAccess if data["tournament_id"].present?
      ids = [data["visit_id"], *Array(data["visit_ids"]), *Array(data["items"]).filter_map { |r| r.is_a?(Hash) ? r["visit_id"] : nil }].compact
      raise Discourse::InvalidAccess if p.visits.where(id: ids).joins(:tournament_links).exists?
      if data["booking_id"].present?
        raise Discourse::InvalidAccess if p.bookings.where(id: data["booking_id"]).where.not(tournament_id: nil).exists?
      end
      raise Discourse::InvalidAccess if op=="fish_document" && data["settle"].present? && data["settle"]!="later" && !perms.include?("fish_settlement")
      raise Discourse::InvalidAccess if op=="book_calendar" && data["deposit_amount"].to_i.positive? && !perms.include?("pay")
      raise Discourse::InvalidAccess if op=="receive" && data["paid_now"]==true && !perms.include?("pay")
      if op=="receive"
        raise Discourse::InvalidAccess if p.bookings.where(seat: data["seat"],status: "reserved").where.not(tournament_id: nil).exists?
        if data["old_debt_amount"].to_i.positive?
          raise Discourse::InvalidAccess unless perms.include?("customer_debt_pay")
        end
      end
      if %w[customer_debt_pay customer_debt_adjust].include?(op) || (op=="receive" && data["old_debt_amount"].to_i.positive?)
        raise Discourse::InvalidAccess if p.visits.where(customer_id: data["customer_id"],status: "released").joins(:tournament_links).exists?
      end
    end
  end
end
