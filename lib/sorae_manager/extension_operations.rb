# frozen_string_literal: true
require_relative "module_policy"
module ::SoraeManager
  module ExtensionOperations
    MAX_DOC = BusinessOperations::MAX_DOC
    def save_modules
      key = str("module", 40, required: true)
      check!(ModulePolicy::DEFAULTS.key?(key), "Chức năng không hợp lệ.")
      enabled = bool("enabled")
      config = @p.module_settings.deep_dup
      current = ModulePolicy.settings(@p)
      if !enabled && %w[live catch].include?(key)
        check!(!TournamentBridge.event_scope(@p).where(deleted_at: nil,status: %w[open closed running settling]).exists?, "Hoàn tất chương trình đang hoạt động trước khi tắt.")
      end
      if enabled && %w[flip ring overview].include?(key)
        check!(current["inventory"] && current["catch"], "Bật quản lý tồn cá và báo cá trước.")
      end
      if !enabled && %w[inventory catch].include?(key)
        check!(%w[flip ring overview].none? { |m| current[m] }, "Tắt lật vợt, khuyên và tổng quan trước.")
        check!(!@p.fish_movements.where(kind: "catch", outcome: "pending").exists?, "Hoàn tất cá đang chờ xử lý trước.")
      end
      if key == "inventory" && current[key] != enabled
        @p.fish_types.where.not(tracking_unit: nil).update_all(inventory_ready: false)
      end
      config["enabled"] = current.merge(key=>enabled)
      @p.update!(module_settings: config)
      { module: key, before: current[key], enabled: enabled }
    end

    # Layout visibility is independent of module activation and permission checks.
    def save_layout
      group = str("group", 20, required: true)
      allowed, core = { "nav"=>[ModulePolicy::NAV, ModulePolicy::NAV_CORE],
        "quick"=>[ModulePolicy::QUICK, ModulePolicy::QUICK_CORE] }[group]
      check!(allowed, "Nhóm hiển thị không hợp lệ.")
      order, hidden = @data.values_at("order", "hidden")
      check!(order.is_a?(Array) && order.all? { |x| x.is_a?(String) } && order.sort == allowed.sort, "Thứ tự không hợp lệ.")
      check!(hidden.is_a?(Array) && hidden.all? { |x| x.is_a?(String) } && hidden.uniq == hidden && (hidden - (allowed - core)).empty?, "Không thể ẩn mục bắt buộc hoặc mục không hợp lệ.")
      config = @p.module_settings
      before = { order: ModulePolicy.order(@p,group,allowed), hidden: group == "nav" ? ModulePolicy.hidden_nav(@p) : ModulePolicy.hidden_quick(@p) }
      @p.update!(module_settings: config.merge(group=>order, "hidden_#{group}"=>hidden))
      { group: group, before: before, after: { order: order, hidden: hidden } }
    end

    def save_overview_mode
      mode = str("mode", 12, required: true)
      check!(%w[auto always compact].include?(mode), "Chế độ tổng quan không hợp lệ.")
      before = ModulePolicy.overview_mode(@p)
      @p.update!(module_settings: @p.module_settings.merge("overview_mode"=>mode))
      { before: before, after: mode }
    end

    def save_quick_visibility
      key = str("key", 20, required: true)
      check!((ModulePolicy::QUICK - ModulePolicy::QUICK_CORE).include?(key), "Nút này không thể ẩn.")
      hidden = ModulePolicy.hidden_quick(@p)
      hidden = bool("hidden") ? (hidden | [key]) : (hidden - [key])
      @p.update!(module_settings: @p.module_settings.merge("hidden_quick"=>hidden))
      { key: key, hidden: hidden.include?(key) }
    end

    def save_fish_group
      groups = ModulePolicy.fish_groups(@p)
      id = str("group_id",20)
      group = id && groups.find { |g| g["id"] == id }
      check!(!id || group, "Nhóm cá không tồn tại.")
      check!(group || groups.length < 50, "Tối đa 50 nhóm cá.")
      name = str("name",80,required:true)
      check!(groups.none? { |g| g != group && g["name"].casecmp?(name) }, "Tên nhóm đã có.")
      color = str("color",12,required:true)
      check!(%w[blue green amber purple teal gray].include?(color), "Màu không hợp lệ.")
      if group
        group.merge!("name"=>name,"color"=>color)
      else
        groups << {"id"=>SecureRandom.hex(8),"name"=>name,"color"=>color}
      end
      @p.update!(module_settings:@p.module_settings.merge("fish_groups"=>groups))
      {groups:groups}
    end

    def delete_fish_group
      id = str("group_id",20,required:true)
      groups = ModulePolicy.fish_groups(@p)
      check!(groups.any? { |g| g["id"] == id }, "Nhóm không tồn tại.")
      check!(@p.fish_types.none? { |f| ModulePolicy.fish_group(@p,f)==id }, "Chuyển hoặc xóa các loại cá trong nhóm trước.")
      check!(@p.reward_rules.none? { |r| r.fish_group_ids.include?(id) }, "Đổi nhóm áp dụng của khuyên trước.")
      @p.update!(module_settings:@p.module_settings.merge("fish_groups"=>groups.reject { |g| g["id"]==id }))
      {group_id:id}
    end

    def order_fish_group
      groups = ModulePolicy.fish_groups(@p)
      order = @data["order"]
      check!(order.is_a?(Array) && order.all? { |id| id.is_a?(String) } && order.sort==groups.map { |g| g["id"] }.sort, "Thứ tự không hợp lệ.")
      @p.update!(module_settings:@p.module_settings.merge("fish_groups"=>order.map { |id| groups.find { |g| g["id"]==id } }))
      {groups:order}
    end

    def delete_fish_catalog
      f = item(@p.fish_types,"fish_type_id")
      used = @p.fish_movements.where(fish_type_id:f.id).exists? ||
        Catch.where(visit_id:@p.visits.select(:id)).where("fish_type_id = ? OR (fish_type_id IS NULL AND lower(species)=lower(?))",f.id,f.name).exists? ||
        @p.reward_rules.where(fish_type_id:f.id).exists? ||
        @p.fish_documents.where("items @> ?::jsonb", [{fish_type_id:f.id}].to_json).exists? ||
        f.stock_grams.to_i != 0 || f.stock_cost.to_i != 0
      if used
        f.update!(catalog_active:false)
      else
        f.destroy!
      end
      {fish_type_id:f.id,name:f.name,archived:used}
    end

    def delete_plan_group
      id = str("group_id",40,required:true)
      config = @p.module_settings.deep_dup
      groups = Array(config["plan_groups"])
      check!(groups.any? { |g| g["id"]==id }, "Nhóm ca không tồn tại.")
      config["plan_groups"] = groups.reject { |g| g["id"]==id }
      config["plan_groups_by_id"] = (config["plan_groups_by_id"] || {}).reject { |_,v| v==id }
      @p.update!(module_settings:config)
      {group_id:id}
    end

    def delete_plan
      r = item(@p.plans,"plan_id")
      check!(!@p.bookings.where(plan_id:r.id,status:"reserved").exists?, "Ca còn lịch đặt; xử lý lịch trước khi ngừng bán.")
      used = @p.bookings.where(plan_id:r.id).exists? ||
        Line.where(visit_id:@p.visits.select(:id),kind:"fishing",source_id:r.id).exists?
      if used
        r.update!(active:false)
      else
        config = @p.module_settings.deep_dup
        config["plan_groups_by_id"] = (config["plan_groups_by_id"] || {}).except(r.id.to_s)
        config["plan_order"] = Array(config["plan_order"]) - [r.id]
        r.destroy!
        @p.update!(module_settings:config)
      end
      {plan_id:r.id,name:r.name,archived:used}
    end

    def save_fish_catalog
      r = find_or_new(@p.fish_types)
      check!(r.persisted? || @p.fish_types.count < 500, "Tối đa 500 loại cá mỗi hồ.")
      name = str("name",80,required: true)
      unique_name!(@p.fish_types,r,name)
      unit = str("unit",8,required: true)
      check!(%w[head gram].include?(unit), "Chọn đơn vị quản lý.")
      has_history = r.persisted? && (@p.fish_movements.where(fish_type_id:r.id).exists? || Catch.where(visit_id:@p.visits.select(:id),fish_type_id:r.id).exists? || @p.fish_documents.where("items @> ?::jsonb", [{fish_type_id:r.id}].to_json).exists?)
      check!(!has_history || r.tracking_unit.nil? || r.tracking_unit == unit, "Không đổi đơn vị khi đã có lịch sử.")
      group = str("catalog_group",20,required: true)
      check!(ModulePolicy.fish_groups(@p).any? { |g| g["id"]==group }, "Nhóm cá không hợp lệ.")
      r.update!(name: name,catalog_group: group,catalog_active: bool("active"),tracking_unit: unit)
      { fish_type_id:r.id, name:r.name, active:r.catalog_active }
    end

    def save_plan_group
      config = @p.module_settings.deep_dup
      groups = Array(config["plan_groups"])
      id = str("group_id",40)
      group = id && groups.find { |g| g["id"] == id }
      check!(!id || group, "Nhóm ca không tồn tại.")
      check!(group || groups.length < 30, "Tối đa 30 nhóm ca.")
      name = str("name",80,required: true)
      check!(groups.none? { |g| g != group && g["name"].downcase == name.downcase }, "Tên nhóm đã có.")
      color = str("color",12,required: true)
      check!(%w[blue green amber purple teal gray].include?(color), "Màu không hợp lệ.")
      if group
        group.merge!("name"=>name, "color"=>color)
      else
        groups << {"id"=>SecureRandom.uuid, "name"=>name, "color"=>color}
      end
      @p.update!(module_settings: config.merge("plan_groups"=>groups))
      { groups: groups }
    end

    def order_plan
      config = @p.module_settings.deep_dup
      order = @data["order"]
      if @data["group"] == "groups"
        groups = Array(config["plan_groups"])
        check!(order.is_a?(Array) && order.all? { |x| x.is_a?(String) } && order.sort==groups.map { |g| g["id"] }.sort, "Danh sách nhóm không hợp lệ.")
        @p.update!(module_settings: config.merge("plan_groups"=>order.map { |id| groups.find { |g| g["id"] == id } }))
        return { groups: order }
      end
      check!(order.is_a?(Array) && order.all? { |x| x.is_a?(Integer) } && order.sort==@p.plans.pluck(:id).sort, "Danh sách ca không hợp lệ.")
      @p.update!(module_settings: config.merge("plan_order"=>order))
      { order: order }
    end

    def order_modules
      group = str("group", 20, required: true)
      allowed = { "nav"=>ModulePolicy::NAV, "quick"=>ModulePolicy::QUICK }[group]
      check!(allowed, "Nhóm sắp xếp không hợp lệ.")
      order = @data["order"]
      check!(order.is_a?(Array) && order.all? { |r| r.is_a?(String) } && order.sort == allowed.sort, "Danh sách sắp xếp không hợp lệ.")
      before = ModulePolicy.order(@p,group,allowed)
      @p.update!(module_settings: @p.module_settings.merge(group=>order))
      { group: group, before: before, after: order }
    end

    def save_member
      username = str("username", 100, required: true)
      user = ::User.find_by(username_lower: username.delete_prefix("@").downcase)
      check!(user && user.active? && !user.suspended? && !user.staged? && user.id != @p.pond.owner_id, "Tài khoản không hợp lệ hoặc là chủ hồ.")
      permissions = @data["permissions"]
      check!(permissions.is_a?(Array) && permissions.all? { |r| r.is_a?(String) && (ModulePolicy::STAFF_ACTIONS + ["full_read","operational_read"]).include?(r) }, "Quyền không hợp lệ.")
      permissions = permissions.uniq
      check!(permissions.include?("full_read") || (permissions - ModulePolicy::LIMITED).empty? || (permissions.include?("operational_read") && (permissions - ModulePolicy::STAFF_LEVELS["3"][:permissions]).empty?), "Quyền điều hành tài chính và khách hàng cần cấp quyền xem đầy đủ một cách rõ ràng.")
      row = optional_id("member_id") ? item(@p.members,"member_id") : @p.members.find_or_initialize_by(user_id: user.id)
      check!(row.user_id==user.id,"Không đổi username khi sửa quyền; thu hồi rồi thêm tài khoản mới.")
      check!(row.persisted? || @p.members.count < 10, "Tối đa 10 tài khoản được chia sẻ cho mỗi hồ.")
      before = row.permissions
      row.update!(permissions: permissions)
      { user_id: user.id, username: user.username, before: before, after: permissions }
    end

    def remove_member
      row = item(@p.members, "member_id")
      before = row.permissions
      row.destroy!
      { user_id: row.user_id, removed: true, before: before }
    end

    def managed_time
      t = @data["occurred_at"].present? ? local_time("occurred_at") : Time.current
      check!(t.year.between?(2000,2100) && t <= Time.current + 1.minute, "Thời điểm không hợp lệ hoặc ở tương lai.")
      t
    end

    def inventory_type
      f = item(@p.fish_types, "fish_type_id")
      unit = str("unit", 8, required: true)
      check!(%w[head gram].include?(unit), "Chọn đơn vị tồn.")
      # Unit becomes immutable after the first journal entry.
      has_history = @p.fish_movements.where(fish_type_id:f.id).exists? || Catch.where(visit_id:@p.visits.select(:id),fish_type_id:f.id).exists? || @p.fish_documents.where("items @> ?::jsonb", [{fish_type_id:f.id}].to_json).exists?
      check!(!has_history || f.tracking_unit.nil? || f.tracking_unit == unit, "Không đổi đơn vị khi đã có lịch sử.")
      f.update!(tracking_unit: unit, low_stock: int("low_stock",0,1_000_000_000))
      { fish_type_id: f.id, unit: unit }
    end

    def inventory_balance(f)
      scope = @p.fish_movements.where(fish_type_id: f.id)
      [scope.sum(:lake_delta), scope.sum(:trang_delta)]
    end

    def tracked_fish
      f = item(@p.fish_types.where(catalog_active: true).where.not(tracking_unit: nil), "fish_type_id")
      check!(f.inventory_ready?, "Hãy đối soát tồn đầu kỳ của loại cá trước.")
      f
    end

    def movement!(f, kind, at:, units: nil, weight: nil, lake: 0, trang: 0, **extra)
      a,b = inventory_balance(f)
      check!(a+lake >= 0 && b+trang >= 0, "Tồn cá không đủ. Kiểm tra lại hoặc đối soát tồn.")
      baseline = @p.fish_movements.where(fish_type_id: f.id,kind: "reconcile").minimum(:occurred_at)
      check!(kind=="reconcile" || !baseline || at >= baseline.change(sec: 0), "Thời điểm trước tồn đầu kỳ đã đối soát.")
      @p.fish_movements.create!(fish_type_id: f.id, kind: kind, unit: f.tracking_unit, actor_id: @actor.id,
        occurred_at: at, units: units, weight_grams: weight, lake_delta: lake, trang_delta: trang, **extra)
    end

    def inventory_reconcile
      f = item(@p.fish_types.where.not(tracking_unit: nil), "fish_type_id")
      check!(!@p.fish_movements.where(fish_type_id: f.id,kind: "catch",outcome: "pending").exists?, "Xử lý cá đang chờ trước khi đối soát.")
      lake = int("lake",0,1_000_000_000)
      trang = int("trang",0,1_000_000_000)
      check!(f.tracking_unit != "gram" || trang == f.stock_grams, "Tồn tráng theo kg phải trùng sổ cá hiện tại; điều chỉnh phiếu cá trước.")
      a,b = inventory_balance(f)
      r = movement!(f,"reconcile",at: Time.current,lake: lake-a,trang: trang-b,note: str("reason",250,required: true))
      f.update!(inventory_ready: true)
      { movement_id: r.id, fish_type_id: f.id, before: [a,b], after: [lake,trang] }
    end

    def inventory_stock
      f = tracked_fish
      kind = str("kind",20,required: true)
      check!(%w[external transfer loss].include?(kind),"Chọn nghiệp vụ bồi/hao hụt.")
      units = int("units",1,1_000_000_000)
      grams = f.tracking_unit == "gram" ? units : (@data["grams"].blank? ? nil : int("grams",1,1_000_000_000))
      at = managed_time
      note = str("note",500,required: kind == "loss")
      doc = nil
      if kind == "external"
        total = int("total",0,MAX_DOC)
        # Use legacy document+settlement ledger exactly once. No cash without confirmation.
        doc = @p.fish_documents.create!(kind: "stock",mode: "lake",actor_id: @actor.id,occurred_at: at,
          items: [{ "fish_type_id"=>f.id,"name"=>f.name,"grams"=>grams,"count"=>f.tracking_unit=="head" ? units : nil,"price"=>0,"value"=>total,"cost"=>0 }],
          original_total: total,total: total,party: str("party",120),note: note)
        method = str("settle",20) || "later"
        check!(%w[later cash transfer].include?(method),"Chọn cách thanh toán.")
        if method != "later" && total.positive?
          check!(@data["confirmed"] == true,"Xác nhận đã thực chi.")
          fish_settle!(doc,total,method)
        end
        r = movement!(f,"stock",at: at,units: units,weight: grams,lake: units,source_id: doc.id,note: note)
      elsif kind == "transfer"
        check!(grams.present? || f.stock_grams.zero?, "Nhập số kg để đồng bộ sổ cá tráng hiện tại.")
        if grams
          check!(f.stock_grams >= grams,"Không đủ kg trong sổ tráng.")
          cost = grams == f.stock_grams ? f.stock_cost : (f.stock_cost*grams+f.stock_grams/2)/f.stock_grams
          f.update!(stock_grams: f.stock_grams-grams,stock_cost: f.stock_cost-cost)
        end
        r = movement!(f,"transfer",at: at,units: units,weight: grams,lake: units,trang: -units,note: note)
      else
        r = movement!(f,"loss",at: at,units: units,weight: grams,lake: -units,note: note)
      end
      { movement_id: r.id, fish_document_id: doc&.id, fish_type_id: f.id, kind: kind, occurred_at: at.iso8601 }
    end

    # Existing fish transactions remain unchanged if the optional module is off.
    # If tracking is active, journal the already-accounted operation, never create a second receipt.
    def sync_inventory_document!(doc)
      return unless ModulePolicy.on?(@p,"inventory")
      doc.items.each do |row|
        f = @p.fish_types.find(row["fish_type_id"])
        next unless f.tracking_unit && f.inventory_ready?
        units = f.tracking_unit == "head" ? row["count"] : row["grams"]
        check!(units.to_i.positive?, "Nhập số con trắm đen trên phiếu để đồng bộ tồn.")
        source = nil
        lake,trang = case doc.kind
        when "stock" then [units,0]
        when "buy"
          if doc.visit_id
            raw = Array(@data["items"]).find { |x| x["fish_type_id"].to_i==f.id }
            source_id = raw && raw["catch_movement_id"]
            check!(source_id.to_s.match?(/\A\d{1,15}\z/), "Nhập mã báo cá đang chờ/đã mang về để thu mua, tránh trừ tồn hai lần.")
            source = @p.fish_movements.where(kind: "catch",visit_id: doc.visit_id,fish_type_id: f.id,outcome: %w[pending keep]).find(source_id)
            check!(!source.units || source.units==units, "Số con/kg trên phiếu phải khớp báo cá cần thu mua.")
            check!(!@p.reward_claims.where(fish_movement_id: source.id,voided_at: nil,kind: "flip").exists?, "Cá đã tính lật vợt.")
            # A kept catch already left the lake. A pending catch has not.
            lake_change = doc.mode=="trang" ? (source.outcome=="keep" ? 0 : -units) : (source.outcome=="keep" ? units : 0)
            source.update!(outcome: doc.mode=="trang" ? "buy_trang" : "buy_lake",units: units,weight_grams: row["grams"])
            [lake_change,doc.mode=="trang" ? units : 0]
          else
            # A purchase not linked to a visit is an external source.
            doc.mode=="trang" ? [0,units] : [units,0]
          end
        when "sell" then [0,-units]
        when "adjust"
          case doc.mode
          when "count_up" then [0,units]
          when "lake" then [units,-units]
          else [0,-units]
          end
        end
        movement!(f,"document_#{doc.kind}",at: doc.occurred_at||doc.created_at,units: units,weight: row["grams"],lake: lake,trang: trang,source_id: doc.id,visit_id: doc.visit_id,note: doc.reason)
      end
    end

    def managed_catch
      v = open_visit
      check!(!v.tournament_links.where(released_at: nil).exists?, "Báo cá giải trong SORAE TRỰC TIẾP; không nhập trùng.")
      f = tracked_fish
      qty = @data["quantity"].blank? ? 1 : int("quantity",1,1000)
      grams = @data["grams"].blank? ? nil : int("grams",1,1_000_000_000)
      check!(f.tracking_unit=="head" || grams.nil? || qty==1,"Cân từng con hoặc báo số lượng không cân.")
      units = f.tracking_unit=="head" ? qty : grams
      outcome = str("outcome",20,required: true)
      check!(%w[pending release keep flip].include?(outcome),"Chọn cách xử lý cá.")
      check!(outcome!="flip" || ModulePolicy.on?(@p,"flip"),"Lật vợt đang tắt.")
      check!(outcome!="keep" || units.present?, "Chưa có kg: chọn chờ xử lý.")
      check!(v.catches.count < 2000,"Đã đạt giới hạn báo cá.")
      at = managed_time
      note = str("note",500)
      c = v.catches.create!(quantity: qty, grams: (qty==1 && grams && grams<=1_000_000 ? grams : nil),species: f.name,fish_type_id:f.id,occurred_at:at,reported_seat:v.seat,reported_guest:v.guest_name,note: note)
      snapshot = reward_snapshot(f.id,at,outcome=="flip" ? %w[flip ring] : %w[ring])
      r = movement!(f,"catch",at: at,units: units,weight: grams,lake: outcome=="keep" ? -units : 0,outcome: outcome,visit_id: v.id,catch_id: c.id,note: note,reward_snapshot: snapshot)
      { visit_id: v.id, catch_id: c.id, movement_id: r.id, outcome: outcome }
    end

    def resolve_fish
      r = item(@p.fish_movements.where(kind: "catch",outcome: "pending"),"movement_id")
      f = @p.fish_types.find(r.fish_type_id)
      check!(f.inventory_ready?, "Cần đối soát tồn trước.")
      outcome = str("outcome",20,required: true)
      check!(%w[release keep flip].include?(outcome),"Chọn cách xử lý.")
      check!(outcome!="flip" || ModulePolicy.on?(@p,"flip"),"Lật vợt đang tắt.")
      grams = @data["grams"].blank? ? r.weight_grams : int("grams",1,1_000_000_000)
      units = f.tracking_unit=="head" ? r.units : grams
      check!(outcome!="keep" || units.present?, "Nhập kg hoặc chọn thả hồ.")
      at = managed_time
      check!(at >= r.occurred_at.change(sec: 0),"Giờ xử lý trước khi lên cá.")
      move = movement!(f,"resolve",at: at,units: units,weight: grams,lake: outcome=="keep" ? -units : 0,source_id: r.id,visit_id: r.visit_id,note: str("note",500))
      snapshot = r.reward_snapshot
      snapshot += reward_snapshot(f.id,at,["flip"]) if outcome=="flip"
      r.update!(outcome: outcome, units: units,weight_grams: grams,reward_snapshot: snapshot)
      { visit_id: r.visit_id, movement_id: r.id, resolution_id: move.id, outcome: outcome }
    end

    def void_managed_catch
      r = item(@p.fish_movements.where(kind: "catch").where.not(outcome: "void"),"movement_id")
      check!(!%w[buy_trang buy_lake].include?(r.outcome),"Cá đã liên kết phiếu thu mua; không hủy riêng.")
      check!(!@p.reward_claims.where(fish_movement_id: r.id,voided_at: nil).exists?, "Hủy khoản thưởng chưa trao trước khi hủy cá.")
      f = @p.fish_types.find(r.fish_type_id)
      reason = str("reason",250,required: true)
      check!(f.inventory_ready? || (r.lake_delta.zero? && r.trang_delta.zero? && r.outcome!="keep"), "Cần đối soát tồn trước.")
      movement!(f,"void_catch",at: Time.current,lake: r.outcome=="keep" ? r.units : 0,source_id: r.id,visit_id: r.visit_id,note: reason)
      @p.visits.find(r.visit_id).catches.find(r.catch_id).update!(voided_at: Time.current)
      r.update!(outcome: "void")
      { visit_id: r.visit_id, catch_id: r.catch_id, movement_id: r.id, reason: reason }
    end

    def ring_delta!(rule, action, qty, note: nil, claim: nil)
      delta = {"add_lake"=>[qty,0],"add_store"=>[0,qty],"attach"=>[qty,-qty],
        "remove"=>[-qty,qty],"lose_lake"=>[-qty,0],"lose_store"=>[0,-qty],
        "returned"=>[0,0],"reattached"=>[0,0]}[action]
      check!(delta, "Chọn cách xử lý khuyên.")
      scope = @p.ring_movements.where(reward_rule_id:rule.id)
      check!(scope.sum(:lake_delta)+delta[0]>=0 && scope.sum(:store_delta)+delta[1]>=0, "Số khuyên không đủ; kiểm tra tồn trước.")
      check!(!%w[returned reattached].include?(action) || scope.sum(:lake_delta)>=qty, "Chưa đủ khuyên trong hồ.")
      scope.create!(profile_id:@p.id,actor_id:@actor.id,reward_claim_id:claim&.id,action:action,quantity:qty,lake_delta:delta[0],store_delta:delta[1],note:note,occurred_at:Time.current)
    end

    def ring_stock
      rule = item(@p.reward_rules.where(kind:"ring"),"reward_rule_id")
      check!(ModulePolicy.on?(@p,"ring") && rule.track_stock, "Bật theo dõi số lượng khuyên trước.")
      action = str("action",24,required:true)
      check!(%w[add_lake add_store attach remove lose_lake lose_store].include?(action),"Thao tác tồn không hợp lệ.")
      r = ring_delta!(rule,action,int("quantity",1,1_000_000),note:str("note",500,required:true))
      {reward_rule_id:rule.id,ring_movement_id:r.id,action:action,lake_delta:r.lake_delta,store_delta:r.store_delta}
    end

    def delete_reward_rule
      rule = item(@p.reward_rules,"reward_rule_id")
      used = @p.reward_claims.where(reward_rule_id:rule.id).exists? ||
        @p.ring_movements.where(reward_rule_id:rule.id).exists? ||
        @p.fish_movements.where("reward_snapshot @> ?::jsonb",[{id:rule.id}].to_json).exists?
      if used
        rule.update!(active:false)
      else
        rule.destroy!
      end
      {reward_rule_id:rule.id,name:rule.name,archived:used}
    end

    def save_reward_rule
      r = find_or_new(@p.reward_rules)
      kind = str("kind",12,required: true)
      check!(%w[flip ring].include?(kind) && ModulePolicy.on?(@p,kind),"Bật chức năng thưởng tương ứng.")
      check!(!r.persisted? || r.kind == kind,"Không đổi loại quy tắc.")
      fish = optional_id("fish_type_id")
      @p.fish_types.find(fish) if fish
      groups = @data.fetch("fish_group_ids", r.fish_group_ids || [])
      check!(groups.is_a?(Array) && groups.all? { |id| id.is_a?(String) } && groups.uniq==groups && (groups - ModulePolicy.fish_groups(@p).map { |g| g["id"] }).empty?, "Nhóm áp dụng không hợp lệ.")
      check!(groups.empty? || (kind=="ring" && fish.nil?), "Chọn nhóm hoặc loại cá, không chọn cả hai.")
      track = kind=="ring" && @data.fetch("track_stock",r.track_stock)==true
      check!(track || !r.persisted? || !@p.ring_movements.where(reward_rule_id:r.id).exists?, "Đã có sổ khuyên; không tắt theo dõi riêng quy tắc này.")
      amount = int("amount",0,MAX_DOC)
      gift = str("gift_name",250)
      check!(amount.positive? || gift.present?, "Nhập tiền hoặc tên hiện vật.")
      check!(kind!="flip" || (fish && amount.positive? && gift.nil?), "Lật vợt cần loại cá và giá tiền.")
      from = @data["starts_at"].present? ? local_time("starts_at") : nil
      to = @data["ends_at"].present? ? local_time("ends_at") : nil
      check!(!from || !to || to>from,"Giờ kết thúc phải sau giờ bắt đầu.")
      weekday = str("weekdays",20)
      check!(!weekday || weekday.match?(/\A[0-6](,[0-6])*\z/),"Ngày lặp dùng 0–6, cách nhau dấu phẩy (0 là Chủ nhật).")
      start_clock = str("start_clock",5)
      end_clock = str("end_clock",5)
      check!((!start_clock && !end_clock) || [start_clock,end_clock].all? { |x| x && x.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/) } && start_clock < end_clock,"Nhập khung giờ trong cùng ngày.")
      cap = @data["limit_count"].blank? ? nil : int("limit_count",1,1_000_000)
      unique = @data["unique_code"] == true
      check!(kind=="ring" || (!cap && !unique),"Giới hạn và mã dùng cho khuyên.")
      check!(r.persisted? || @p.reward_rules.count < 500,"Tối đa 500 quy tắc.")
      before = r.persisted? ? r.attributes : nil
      price_unit = str("price_unit",8) || "head"
      check!(%w[head kg].include?(price_unit) && (kind=="flip" || price_unit=="head"),"Đơn vị giá không hợp lệ.")
      r.update!(kind: kind, name: str("name",120,required: true),fish_type_id: fish, amount: amount, gift_name: gift, active: bool("active"),
        schedule: { "starts_at"=>from&.iso8601,"ends_at"=>to&.iso8601,"weekdays"=>weekday,"start_clock"=>start_clock,"end_clock"=>end_clock,"stock_day"=>@data["stock_day"]==true,"price_unit"=>price_unit },
        priority: int("priority",0,10000),limit_count: cap,unique_code: unique,fish_group_ids:groups,track_stock:track)
      { reward_rule_id: r.id,before: before,after: r.attributes }
    end

    def applicable_rule?(rule, fish, at)
      return false unless rule.active && (!rule.fish_type_id || rule.fish_type_id==fish)
      if rule.fish_group_ids.any?
        f = @p.fish_types.find_by(id:fish)
        return false unless f && rule.fish_group_ids.include?(ModulePolicy.fish_group(@p,f))
      end
      s = rule.schedule
      local = at.in_time_zone(Presenter::ZONE)
      (!s["stock_day"] || @p.fish_movements.where(fish_type_id: fish,kind: %w[stock document_stock transfer]).where(occurred_at: local.beginning_of_day...local.end_of_day).exists?) &&
        (!s["starts_at"] || at>=Time.iso8601(s["starts_at"])) &&
        (!s["ends_at"] || at<Time.iso8601(s["ends_at"])) &&
        (!s["weekdays"] || s["weekdays"].split(",").include?(local.wday.to_s)) &&
        (!s["start_clock"] || (local.strftime("%H:%M")>=s["start_clock"] && local.strftime("%H:%M")<s["end_clock"]))
    end

    def reward_snapshot(fish, at, kinds)
      candidates = @p.reward_rules.where(kind: kinds.select { |k| ModulePolicy.on?(@p,k) },active: true).order(priority: :desc,id: :desc)
        .select { |r| applicable_rule?(r,fish,at) }
      (candidates.select { |r| r.kind=="ring" } + candidates.select { |r| r.kind=="flip" }).map { |r| r.attributes.slice("id","kind","name","fish_type_id","amount","gift_name","limit_count","unique_code","schedule","priority","fish_group_ids","track_stock") }
    end

    def quick_reward
      v = open_visit
      if v.tournament_links.where(released_at:nil).exists?
        return TournamentBridge.with_link(v) { |_t, _link, _row| quick_reward_for_visit(v) }
      end
      quick_reward_for_visit(v)
    end

    def quick_reward_for_visit(v)
      TournamentBridge.safe_visit!(v, reward: true)
      kind = str("kind",12,required:true)
      check!(%w[flip ring].include?(kind) && ModulePolicy.on?(@p,kind) && ModulePolicy.on?(@p,"catch"),"Chức năng chưa bật.")
      f = item(@p.fish_types.where(catalog_active:true),"fish_type_id")
      at = managed_time
      live = live_reward_source(v, f, kind)
      existing = optional_id("catch_id")
      c = live ? v.catches.find_by(live_weighing_id:live.id,voided_at:nil) : existing && v.catches.where(voided_at:nil,live_weighing_id:nil).find(existing)
      check!(!c || c.fish_type_id==f.id || (c.fish_type_id.nil? && c.species.to_s.casecmp?(f.name)), "Cá đã báo không khớp loại.")
      qty = live ? 1 : c ? c.quantity : int("quantity",1,1000)
      grams = live ? live.weight_grams : @data["grams"].blank? ? c&.grams : int("grams",1,1_000_000)
      check!(grams.nil? || qty==1,"Chỉ cân từng con.")
      r = c && @p.fish_movements.find_by(catch_id:c.id)
      check!(!r || !%w[void buy_trang buy_lake keep].include?(r.outcome) || kind=="ring","Cá đã rời hồ; không thể lật vợt.")
      check!(!r || r.outcome!="void","Cá đã hủy.")
      if !c
        check!(v.catches.count<2000,"Đã đạt giới hạn báo cá.")
        c=v.catches.create!(quantity:qty,grams:grams,species:f.name,fish_type_id:f.id,live_weighing_id:live&.id,occurred_at:live ? (live.caught_at || live.weighed_at) : at,reported_seat:v.seat,reported_guest:v.guest_name,note:str("note",500))
      end
      snapshots = reward_snapshot(f.id,kind=="ring" ? (r&.occurred_at || c.occurred_at || c.created_at) : at,[kind])
      if r
        # Preserve historic ring prices; flip is evaluated at release time.
        snapshots = r.reward_snapshot.select { |x| x["kind"]==kind } if kind=="ring" && r.reward_snapshot.any? { |x| x["kind"]==kind }
        updates = {outcome:kind=="flip" ? "flip" : r.outcome,reward_snapshot:r.reward_snapshot.reject { |x| x["kind"]==kind }+snapshots}
        if kind=="flip" && grams
          updates[:weight_grams]=grams
          updates[:units]=grams if r.unit=="gram"
          c.update!(grams:grams)
        end
        r.update!(updates)
      else
        unit=f.tracking_unit || "gram"
        r=@p.fish_movements.create!(fish_type_id:f.id,kind:"catch",unit:unit,actor_id:@actor.id,occurred_at:c.occurred_at || c.created_at,units:unit=="head" ? qty : grams,weight_grams:grams,lake_delta:0,trang_delta:0,visit_id:v.id,catch_id:c.id,outcome:kind=="flip" ? "flip" : (f.inventory_ready? ? "pending" : "reported"),reward_snapshot:snapshots)
      end
      rule = item(@p.reward_rules,"reward_rule_id")
      check!(rule.kind==kind,"Chọn đúng loại thưởng.")
      original = @data
      @data = original.merge("movement_id"=>r.id,"quantity"=>kind=="flip" ? qty : original["reward_quantity"].presence || 1)
      result = claim_reward
      claim = @p.reward_claims.find(result[:reward_claim_id])
      method = original["method"]
      check!(%w[later cash transfer offset].include?(method),"Chọn hình thức trao.")
      if (method!="later" && claim.amount>0) || original["deliver"]==true
        ModulePolicy.check_staff!(@p,@actor,"settle_reward",original)
        amount=method=="later" ? 0 : method=="offset" ? [[v.balance,0].max,claim.balance].min : claim.balance
        if amount>0 || original["deliver"]==true
          @data={"claim_id"=>claim.id,"amount"=>amount,"method"=>method=="later" ? "cash" : method,"deliver"=>original["deliver"]==true,"confirmed"=>original["confirmed"]==true}
          result.merge!(settle_reward)
        end
      end
      result.merge(catch_id:c.id,movement_id:r.id,remaining:claim.reload.balance)
    ensure
      @data=original if original
    end

    def claim_reward
      r = item(@p.fish_movements.where(kind: "catch").where.not(outcome: "void"),"movement_id")
      v = @p.visits.where.not(status: "cancelled").find(r.visit_id)
      TournamentBridge.safe_visit!(v, reward: true)
      rule = item(@p.reward_rules,"reward_rule_id")
      source_catch = v.catches.find(r.catch_id)
      check!(!source_catch.live_weighing_id || ModulePolicy.owner?(@p,@actor), "Chỉ chủ hồ được ghi thưởng cá của giải.")
      snapshot = r.reward_snapshot.find { |x| x["id"]==rule.id }
      check!(snapshot && ModulePolicy.on?(@p,rule.kind),"Không có bảng thưởng hợp lệ tại thời điểm cá lên/lật vợt, hoặc chương trình đang tắt.")
      if rule.kind=="flip"
        check!(r.outcome=="flip","Xác nhận lật vợt và thả cá trước.")
        check!(!@p.reward_claims.where(fish_movement_id: r.id,kind: "flip",voided_at: nil).exists?, "Cá đã tính lật vợt.")
      end
      if rule.kind=="ring" && (rule.track_stock || source_catch.live_weighing_id.present?)
        check!(!@p.reward_claims.where(fish_movement_id:r.id,reward_rule_id:rule.id,voided_at:nil).exists?, "Đã ghi loại khuyên này cho lượt cá; tránh trao trùng.")
      end
      scope = @p.reward_claims.where(reward_rule_id: rule.id,voided_at: nil)
      qty = rule.kind=="flip" ? source_catch.quantity : (@data["quantity"].blank? ? 1 : int("quantity",1,1000))
      cap = snapshot["limit_count"]
      check!(!cap || scope.sum(:quantity)+qty <= cap,"Đã hết khuyên/quà theo giới hạn.")
      code = str("code",100,required: snapshot["unique_code"])&.downcase
      check!(!code || rule.kind=="ring","Mã riêng chỉ dùng cho khuyên.")
      check!(!code || !@p.reward_claims.where(code: code,voided_at: nil).exists?, "Mã khuyên đã được sử dụng.")
      check!(!code || qty==1,"Mỗi mã khuyên chỉ tương ứng một phần; nhập riêng từng mã.")
      amount = if snapshot.dig("schedule","price_unit")=="kg" && rule.kind=="flip"
        check!(r.weight_grams.to_i>0,"Bảng giá theo kg cần trọng lượng.")
        (snapshot["amount"]*r.weight_grams+500)/1000
      else
        snapshot["amount"]*qty
      end
      if @data["override_price"].present?
        check!(ModulePolicy.owner?(@p,@actor),"Chỉ chủ hồ được đổi giá.")
        adjusted=int("override_price",0,MAX_DOC)
        reason=str("price_reason",250,required:true)
        snapshot=snapshot.merge("override_total"=>adjusted,"price_reason"=>reason)
        amount=adjusted
      end
      check!(amount <= MAX_DOC,"Tổng thưởng vượt giới hạn.")
      claim = @p.reward_claims.create!(reward_rule_id: rule.id,fish_movement_id: r.id,visit_id: v.id,actor_id: @actor.id,
        kind: rule.kind,name: snapshot["name"],quantity: qty,amount: amount,gift_name: snapshot["gift_name"],code: code,proof: str("proof",500),rule_snapshot: snapshot)
      if rule.kind=="ring" && rule.track_stock
        action = str("ring_outcome",24,required:true)
        check!(%w[returned reattached remove lose_lake].include?(action), "Chọn tình trạng khuyên sau khi trao.")
        check!(action!="returned" || !%w[keep buy_trang].include?(r.outcome), "Cá đã rời hồ; chọn tháo khuyên hoặc hao hụt.")
        ring_delta!(rule,action,qty,claim:claim)
      end
      { visit_id: v.id, reward_claim_id: claim.id, amount: amount, gift: claim.gift_name }
    end

    def settle_reward
      claim = item(@p.reward_claims.where(voided_at: nil),"claim_id")
      v = @p.visits.where.not(status: "cancelled").find(claim.visit_id)
      TournamentBridge.safe_visit!(v, reward: true)
      check!(ModulePolicy.owner?(@p,@actor) || !v.tournament_links.exists?, "Không có quyền thay đổi thưởng của giải.")
      amount = int("amount",0,claim.balance)
      method = str("method",20,required: true)
      check!(%w[offset cash transfer].include?(method),"Hình thức không hợp lệ.")
      deliver = @data["deliver"] == true
      check!(amount.positive? || deliver,"Không có nội dung thanh toán.")
      check!(!deliver || (claim.gift_name.present? && !claim.gift_delivered_at),"Quà đã trao hoặc không có quà.")
      check!(@data["confirmed"]==true,"Xác nhận chỉ ghi khoản đã thực trao/cấn.")
      check!(method!="offset" || amount<=v.balance,"Cấn không vượt số tiền còn phải thu; phần còn lại lưu phải trả.")
      credit = method=="offset" ? amount : 0
      paid = amount-credit
      expense = nil
      if amount.positive?
        reward_movement = @p.fish_movements.find_by(id:claim.fish_movement_id)
        linked_catch = reward_movement && v.catches.find_by(id:reward_movement.catch_id)
        tournament_id = linked_catch&.live_weighing_id ? v.tournament_links.order(:id).last&.tournament_id : nil
        expense = @p.expenses.create!(tournament_id: tournament_id, actor_id: @actor.id, name: "#{ {'flip'=>'Lật vợt','ring'=>'Khuyên','rung'=>'Rung'}[claim.kind]} · #{claim.name}"[0,120],amount: amount,credit_amount: credit,
          visit_id: v.id,category: "rung",reference: "sm043:rung:sm044:#{claim.id}:#{SecureRandom.uuid}",payment_method: method=="offset" ? "other" : method,spent_at: Time.current)
        v.update!(award_credit: v.award_credit+credit)
        v.update!(status: "paid") if v.status=="released" && v.balance.zero?
      end
      claim.update!(credit: claim.credit+credit,paid: claim.paid+paid,gift_delivered_at: deliver ? Time.current : claim.gift_delivered_at)
      { visit_id: v.id,reward_claim_id: claim.id,expense_id: expense&.id,credit: credit,paid: paid,gift_delivered: deliver,balance: claim.balance }
    end

    def void_reward
      r = item(@p.reward_claims.where(voided_at: nil),"claim_id")
      check!(ModulePolicy.owner?(@p,@actor) || !@p.visits.find(r.visit_id).tournament_links.exists?, "Không có quyền thay đổi thưởng của giải.")
      check!(r.credit.zero? && r.paid.zero? && !r.gift_delivered_at,"Khoản đã trao/cấn phải đối soát, không hủy trực tiếp.")
      reason = str("reason",250,required: true)
      r.update!(voided_at: Time.current)
      { visit_id: r.visit_id,reward_claim_id: r.id,reason: reason }
    end
  end
end
