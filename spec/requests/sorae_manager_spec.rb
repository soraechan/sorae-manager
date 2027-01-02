# frozen_string_literal: true

require "securerandom"
require "json"

RSpec.describe SoraeManager::ManagerController, type: :request do
  fab!(:owner, :user)
  fab!(:other_owner, :user)
  fab!(:viewer, :user)
  fab!(:admin, :admin)
  fab!(:owner_group) { Fabricate(:group, name: "chu-ho-cau") }
  let(:base) { "/quan-ly-ho-cau" }

  before do
    SiteSetting.sorae_giai_dau_bat = true
    SiteSetting.sorae_manager_enabled = true
    SiteSetting.sorae_manager_owner_group = owner_group.name
    owner_group.add(owner)
    owner_group.add(other_owner)
  end

  def pond_for(user, label)
    SoraeTournaments::Pond.create!(name: "Hồ #{label}", address: "Hà Nội", owner_id: user.id, slug: "ho-cau-#{label}")
  end

  def activate(pond)
    post "#{base}/ponds/#{pond.id}/activate.json"
    expect(response.status).to eq(200)
    SoraeManager::Profile.find_by!(pond_id: pond.id)
  end

  def command(p, op, data, key: SecureRandom.uuid, revision: p.reload.revision)
    post "#{base}/ponds/#{p.pond_id}/command.json",
      params: { operation: op, payload: JSON.generate(data), request_key: key, revision: revision }
    response
  end

  def success(p, op, data, **opts)
    command(p, op, data, **opts)
    expect(response.status).to eq(200), response.body
    response.parsed_body
  end

  def catalog(p, price = 15_000)
    success(p, "save_category", { name: "Nước uống", active: true })
    cat = p.categories.first
    success(p, "save_product", { category_id: cat.id, name: "Trà", price: price, unit: "Chai", active: true })
    success(p, "save_plan", { name: "Ca 6 tiếng", minutes: 360, price: 300_000, active: true })
    [cat, p.products.first, p.plans.first]
  end

  it "allows administrators and exact owner group, denies other owners' data" do
    pond = pond_for(owner, "alpha")
    sign_in(viewer)
    get "#{base}/list.json"
    expect(response.status).to eq(403)
    sign_in(admin)
    get "#{base}/list.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body["ponds"].map { |r| r["id"] }).to include(pond.id)
    sign_in(owner)
    p = activate(pond)
    success(p, "save_customer", { name: "Khách riêng", phone: "0123456789", tier: "VIP", active: true })
    sign_in(other_owner)
    get "#{base}/list.json"
    expect(response.parsed_body["ponds"]).to be_empty
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.status).to eq(404)
    get "#{base}/ponds/#{pond.id}/report.json"
    expect(response.status).to eq(404)
    command(p, "configure", { seat_count: 1, warning_minutes: 15 })
    expect(response.status).to eq(404)
    owner_group.remove(owner)
    sign_in(owner)
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.status).to eq(403)
  end

  it "reuses live pond IDs, independently activates each, and rejects cross-pond category/customer/product IDs" do
    sign_in(owner)
    a = pond_for(owner,"first")
    b = pond_for(owner,"second")
    pa = activate(a)
    pb = activate(b)
    cat, product, plan = catalog(pa)
    catalog(pb, 20_000)
    success(pa, "save_customer", { name: "Anh Nam", active: true })
    customer = pa.customers.first
    command(pb, "save_product", { category_id: cat.id, name: "Other", price: 2, unit: "cái", active: true })
    expect(response.status).to eq(404)
    command(pb, "receive", { seat: 1, plan_id: plan.id })
    expect(response.status).to eq(404)
    command(pb, "receive", { seat: 1, plan_id: pb.plans.first.id, customer_id: customer.id })
    expect(response.status).to eq(404)
    success(pb, "receive", { seat: 1, plan_id: pb.plans.first.id })
    command(pb, "add_service", { visit_id: pb.visits.first.id, product_id: product.id, quantity: 1 })
    expect(response.status).to eq(404)
    expect(pa.products.first.price).to eq(15_000)
    expect(pb.products.first.price).to eq(20_000)
    expect( SoraeTournaments::Pond.where(owner_id: owner.id).count ).to eq(2)
    expect(response.headers["Cache-Control"]).to include("no-store")
  end

  it "snapshots prices, keeps services on move and extension, and settles exactly once" do
    sign_in(owner)
    p = activate(pond_for(owner, "receipt"))
    cat, product, plan = catalog(p)
    success(p, "save_customer", { name: "Anh Nam", tier: "VIP", active: true })
    c = p.customers.first
    success(p, "receive", { seat: 12, plan_id: plan.id, customer_id: c.id })
    v = p.visits.first
    success(p, "add_service", { visit_id: v.id, product_id: product.id, quantity: 2 })
    success(p, "save_product", { id: product.id, category_id: cat.id, name: "Trà mới", price: 20_000, unit: "Chai", active: true })
    key = SecureRandom.uuid
    revision = p.reload.revision
    attrs = { visit_id: v.id, product_id: product.id, quantity: 1 }
    success(p, "add_service", attrs, key: key, revision: revision)
    success(p, "add_service", attrs, key: key, revision: revision)
    expect(v.lines.where(kind: "service").count).to eq(2)
    expect(v.lines.where(kind: "service").order(:id).pluck(:unit_price)).to eq([15_000, 20_000])
    command(p, "move", { visit_id: v.id, seat: 11 }, revision: revision)
    expect(response.status).to eq(409)
    success(p, "move", { visit_id: v.id, seat: 11 })
    expect(v.reload.seat).to eq(11)
    expect(v.customer_id).to eq(c.id)
    success(p, "save_plan", { name: "Nối ca 1h", minutes: 60, price: 50_000, active: true })
    extension = p.plans.find_by!(name: "Nối ca 1h")
    success(p, "extend", { visit_id: v.id, plan_id: extension.id })
    expect(v.calculate_total).to eq(400_000)
    pay = { visit_id: v.id, expected_subtotal: 400_000, discount: 10_000, payment_method: "transfer" }
    paykey, payrev = SecureRandom.uuid, p.reload.revision
    success(p, "checkout", pay, key: paykey, revision: payrev)
    success(p, "checkout", pay, key: paykey, revision: payrev)
    expect(v.reload).to have_attributes(status: "paid", paid_amount: 390_000)
    command(p, "add_service", { visit_id: v.id, product_id: product.id, quantity: 1 })
    expect(response.status).to eq(404)
    date = Time.current.in_time_zone("Asia/Ho_Chi_Minh").to_date.iso8601
    get "#{base}/ponds/#{p.pond_id}/report.json", params: { day: date }
    expect(response.parsed_body["summary"]).to include("paid" => 390_000, "fee" => 350_000, "service" => 50_000, "discount" => 10_000)
    get "#{base}/ponds/#{p.pond_id}/customers/#{c.id}/history.json"
    expect(response.parsed_body).to include("paid" => 390_000, "paid_count" => 1, "total" => 1)
    get "#{base}/ponds/#{p.pond_id}/report.csv", params: { day: date }
    expect(response.status).to eq(200)
    expect(response.body).to include("390000")
    expect(response.headers["Content-Type"]).to include("text/csv")
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/customers/#{c.id}/history.json"
    expect(response.status).to eq(404)
    get "#{base}/ponds/#{p.pond_id}/report.csv", params: { day: date }
    expect(response.status).to eq(404)
  end

  it "protects reserved seats and preserves all history when voiding service lines, fish and expenses" do
    sign_in(owner)
    p = activate(pond_for(owner, "ops"))
    _cat, product, plan = catalog(p)
    arrival = 1.hour.from_now.in_time_zone("Asia/Ho_Chi_Minh").strftime("%Y-%m-%dT%H:%M")
    success(p, "book", { seat: 45, guest_name: "Khách A", arrival_at: arrival })
    b = p.bookings.first
    command(p, "configure", { seat_count: 40, warning_minutes: 10 })
    expect(response.status).to eq(422)
    command(p, "receive", { seat: 45, plan_id: plan.id })
    expect(response.status).to eq(422)
    success(p, "receive", { seat: 45, booking_id: b.id, plan_id: plan.id })
    expect(b.reload.status).to eq("checked_in")
    v = p.visits.first
    command(p, "receive", { seat: 45, plan_id: plan.id })
    expect(response.status).to eq(422)
    success(p, "add_service", { visit_id: v.id, product_id: product.id, quantity: 1 })
    line = v.lines.where(kind: "service").first
    success(p, "void_line", { visit_id: v.id, line_id: line.id, reason: "Khách đổi ý" })
    expect(line.reload.voided_at).to be_present
    expect(v.calculate_total).to eq(300_000)
    command(p, "record_catch", { visit_id: v.id, quantity: 2, grams: 4000 })
    expect(response.status).to eq(422)
    success(p, "record_catch", { visit_id: v.id, quantity: 2 })
    r = v.catches.first
    success(p, "void_catch", { visit_id: v.id, catch_id: r.id, reason: "Báo nhầm" })
    expect(r.reload.voided_at).to be_present
    success(p, "add_expense", { name: "Mua đồ", amount: 50_000 })
    expense = p.expenses.first
    success(p, "void_expense", { expense_id: expense.id, reason: "Ghi nhầm" })
    expect(expense.reload.voided_at).to be_present
    expect(p.events.where(operation: "void_expense").count).to eq(1)
  end
  it "keeps the occupied seat on prepayment, records new service debt and collects after release once" do
    sign_in(owner)
    p = activate(pond_for(owner, "payment-bridge"))
    _, product, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id, paid_now: true, payment_method: "cash" })
    v = p.visits.last
    expect(v.reload).to have_attributes(status: "open", paid_amount: 300_000)
    expect(v.payments.sum(:amount)).to eq(300_000)
    success(p, "add_service", { visit_id: v.id, product_id: product.id, quantity: 1 })
    amount = v.reload.balance
    expect(amount).to be > 0
    command(p, "release", { visit_id: v.id, confirm_unpaid: false })
    expect(response.status).to eq(422)
    success(p, "release", { visit_id: v.id, confirm_unpaid: true })
    expect(v.reload.status).to eq("released")
    success(p, "receive", { seat: 1, plan_id: plan.id })
    key, rev = SecureRandom.uuid, p.reload.revision
    data = { visit_id: v.id, amount: amount, payment_method: "transfer" }
    success(p, "pay", data, key: key, revision: rev)
    success(p, "pay", data, key: key, revision: rev)
    expect(v.reload.status).to eq("paid")
    expect(v.payments.count).to eq(2)
    expect(p.visits.where(status: "open", seat: 1).count).to eq(1)
  end

  it "receives registered competition seats atomically without recording duplicate payment" do
    sign_in(owner)
    SiteSetting.sorae_giai_dau_manager_only = true
    pond = pond_for(owner, "batch-registration")
    p = activate(pond)
    _, _, plan = catalog(p)
    local = ->(time) { time.in_time_zone("Asia/Ho_Chi_Minh").strftime("%Y-%m-%dT%H:%M") }
    post "/giai-dau/create.json", params: { manager_pond_id: pond.id, tournament: {
      mode: "live", program_kind: "tournament", recording_mode: "flexible", title: "Giải nhận nhóm",
      pond_name: pond.name, address: "Hà Nội", capacity: p.seat_count.to_s, fishing_type: "Câu đài",
      award_categories_json: [{key: "biggest", kind: "biggest"}].to_json,
      starts_at: local.call(1.hour.ago), ends_at: local.call(2.hours.from_now)
    } }
    expect(response.status).to eq(201), response.body
    t = SoraeTournaments::Tournament.find(response.parsed_body["id"])
    post "/giai-dau/#{t.id}/entries.json", params: { operation: "add", name: "Anh A", quantity: "2" }
    expect(response.status).to eq(200), response.body
    rows = t.entries.order(:entry_number).to_a
    rows.each_with_index do |entry, i|
      post "/giai-dau/#{t.id}/entries.json", params: { operation: "attendance", entry_id: entry.id, attendance: "arrived" }
      expect(response.status).to eq(200)
      post "/giai-dau/#{t.id}/entries.json", params: { operation: "assign", entry_id: entry.id, seat: (i + 1).to_s }
      expect(response.status).to eq(200)
    end
    payload = { tournament_id: t.id, plan_id: plan.id, entry_ids: rows.map(&:id) }
    success(p, "receive", { seat: 2, plan_id: plan.id, guest_name: "Khách khác" })
    command(p, "receive_competition_batch", payload)
    expect(response.status).to eq(422)
    expect(t.entries.where.not(received_at: nil).count).to eq(0)
    expect(p.visits.where(seat: 1).count).to eq(0)
    # The independent customer is released using normal Manager operations.
    v = p.visits.find_by!(seat: 2)
    success(p, "release_unpaid", { visit_id: v.id, confirm_unpaid: true })
    success(p, "receive_competition_batch", payload)
    expect(t.entries.where.not(received_at: nil).count).to eq(2)
    expect(p.visits.where(status: "open").map(&:paid_amount)).to eq([0, 0])
    command(p, "receive_competition_batch", payload)
    expect(response.status).to eq(422)
  end

  it "creates a Manager event for the exact pond, links occupancy, keeps financial data private and records fish once" do
    sign_in(owner)
    SiteSetting.sorae_giai_dau_manager_only = true
    pond = pond_for(owner, "bridge")
    p = activate(pond)
    _, product, plan = catalog(p)
    local = ->(time) { time.in_time_zone("Asia/Ho_Chi_Minh").strftime("%Y-%m-%dT%H:%M") }
    post "/giai-dau/create.json", params: { manager_pond_id: pond.id, tournament: {
      mode: "live", program_kind: "tournament", recording_mode: "flexible",
      title: "Giải liên kết", pond_name: "Tên không được thay ID", address: "Hà Nội", capacity: "45",
      award_categories_json: [{key:"biggest",kind:"biggest"},{key:"most",kind:"most",species_scope:"all"},{key:"old-custom",kind:"custom",title:"Giải cũ"}].to_json,
      fishing_type: "Câu đài", starts_at: local.call(1.hour.ago), ends_at: local.call(2.hours.from_now),
    } }
    expect(response.status).to eq(201), response.body
    t = SoraeTournaments::Tournament.find(response.parsed_body["id"])
    expect(t).to have_attributes(pond_id: pond.id, owner_id: owner.id, capacity: p.seat_count, manager_managed: true)
    post "/giai-dau/#{t.id}/transition.json", params: { target: "running" }
    expect(response.status).to eq(200)
    success(p, "receive", { seat: 1, plan_id: plan.id, tournament_id: t.id, guest_name: "Khách riêng", guest_phone:"0912345678", paid_now: true, payment_method: "cash", fee_mode: "surcharge", surcharge: 20_000 })
    v = p.visits.last
    expect(v.balance).to eq(0)
    expect(v.paid_amount).to eq(320_000)
    expect(t.seat_assignments.find_by!(seat: 1)).to have_attributes(occupied: true, angler_label: "Khách riêng")
    command(p, "move", { visit_id: v.id, seat: 2 })
    expect(response.status).to eq(422)
    post "/giai-dau/#{t.id}/seat-status.json", params: { seat: 1, seat_action: "check_out" }
    expect(response.status).to eq(422)
    key = SecureRandom.uuid
    2.times do
      post "/giai-dau/#{t.id}/weighings.json", params: { seat: 1, fish_quantity: "1", request_key: key, species: "Cá chép", weight_kg:"3" }
      expect(response.status).to eq(200), response.body
    end
    expect(t.weighings.where(manager_visit_id: v.id).count).to eq(1)
    live = t.weighings.find_by!(manager_visit_id: v.id)
    shadow = v.catches.create!(live_weighing_id:live.id,quantity:1,species:live.species,occurred_at:live.weighed_at,reported_seat:v.seat,reported_guest:v.guest_name)
    day = (live.caught_at || live.weighed_at).in_time_zone("Asia/Ho_Chi_Minh").to_date
    get "#{base}/ponds/#{pond.id}/catch-log.json", params: {day:day.iso8601}
    expect(response.status).to eq(200)
    expect(response.parsed_body["fish_count"]).to eq(1)
    expect(response.parsed_body["rows"]).to contain_exactly(a_hash_including("id"=>"live:#{live.id}","source"=>"live","editable"=>false,"tournament_title"=>t.title,"tournament_slug"=>t.public_slug))
    shadow.destroy!
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.parsed_body["visits"].first["fish_count"]).to eq(1)
    expect(response.parsed_body["visits"].first["session_ca"]).to eq("Ca 1")
    get "/giai-dau/#{t.id}.json"
    expect(response.parsed_body["can_manage"]).to eq(false)
    expect(response.parsed_body["seats"].first["public_angler"]).to eq("Khách riêng")
    expect(response.parsed_body["seats"].first["session_ca"]).to eq("Ca 1")
    expect(response.parsed_body["history"].first["session_ca"]).to eq("Ca 1")
    expect(response.body).not_to include("0912345678", "guest_phone", "paid_amount", "manager_visit_id")
    success(p, "edit_guest", {visit_id:v.id, guest_name:"Anh Cường", guest_phone:"0912345678"})
    get "/giai-dau/#{t.id}.json"
    expect(response.parsed_body["history"].first["public_angler"]).to eq("Anh Cường")
    expect(response.body).not_to include("0912345678", "guest_phone")
    get "/giai-dau/#{t.id}.json", params: { manager_pond_id: pond.id }
    expect(response.parsed_body["can_manage"]).to eq(true)
    award = response.parsed_body["awards"].find { |a| a["key"] == "biggest" }
    post "/giai-dau/#{t.id}/manual-award.json", params: {manager_pond_id:pond.id,award_key:"biggest",candidate_token:award["candidate_token"],operation:"confirm"}
    expect(response.status).to eq(200), response.body
    success(p, "receive", {seat:2, plan_id:plan.id, tournament_id:t.id, guest_name:"Khách còn nợ"})
    debt = p.visits.find_by!(seat:2, status:"open")
    balance = debt.balance
    payload = {visit_ids:[v.id,debt.id], confirm_release:true, confirm_unpaid:false}
    command(p, "batch_release", payload)
    expect(response.status).to eq(422)
    expect(v.reload.status).to eq("open")
    expect(debt.reload.status).to eq("open")
    key, revision = SecureRandom.uuid, p.reload.revision
    payload[:confirm_unpaid] = true
    2.times { success(p, "batch_release", payload, key:key, revision:revision) }
    expect(v.reload.status).to eq("paid")
    expect(v.paid_amount).to eq(320_000)
    expect(debt.reload.status).to eq("released")
    expect(debt.balance).to eq(balance)
    expect(debt.payments.count).to eq(0)
    expect(t.seat_assignments.where(seat:[1,2],occupied:true)).to be_empty
    expect(v.tournament_links.first.released_at).to be_present
    expect(live.reload.manager_visit_id).to eq(v.id)
    expect(t.weighings.valid_records.count).to eq(1)
    # A replacement may compete, but must have a separate visit and fish history.
    success(p,"receive",{seat:1,plan_id:plan.id,tournament_id:t.id,guest_name:"Khách mới",fee_mode:"base",save_as_customer:true,guest_phone:"0987654321"})
    replacement = p.visits.find_by!(seat:1,status:"open")
    expect(replacement.customer.name).to eq("Khách mới")
    expect(replacement.tournament_links.first.tournament_id).to eq(t.id)
    expect(replacement.id).not_to eq(v.id)
    expect(v.reload.paid_amount).to eq(320_000)
    expect(t.weighings.where(manager_visit_id:replacement.id).count).to eq(0)
    success(p,"book",{seat:2,tournament_id:t.id,guest_name:"Khách mới",arrival_at:local.call(10.minutes.from_now)})
    post "/giai-dau/#{t.id}/weighings.json", params: {seat:1,fish_quantity:"1",request_key:SecureRandom.uuid,species:"Cá chép",weight_kg:"5"}
    expect(response.status).to eq(200), response.body
    expect(t.weighings.where(manager_visit_id:v.id).count).to eq(1)
    expect(t.weighings.where(manager_visit_id:replacement.id).count).to eq(1)
    get "/giai-dau/#{t.id}.json"
    expect(response.parsed_body["seats"].first["public_angler"]).to eq("Khách mới")
    expect(response.parsed_body["seats"].first["session_ca"]).to eq("Ca 2")
    expect(response.parsed_body["history"].map { |r| r["public_angler"] }).to contain_exactly("Anh Cường", "Khách mới")
    expect(response.parsed_body["history"].all? { |r| r["session_label"].present? }).to eq(true)
    visits_by_name = response.parsed_body["history"].index_by { |r| r["public_angler"] }
    expect(visits_by_name["Anh Cường"]["session_label"]).to start_with("Ca 1 · Vào")
    expect(visits_by_name["Khách mới"]["session_label"]).to start_with("Ca 2 · Vào")

    kept = response.parsed_body["awards"].find { |a| a["key"] == "biggest" }
    expect(kept["confirmed"]).to eq(true)
    expect(kept["result"]["session_ca"]).to eq("Ca 1")
    expect(kept["result"]).to include("weight_grams"=>3000,"public_angler"=>"Anh Cường")
    expect(kept["result"]["session_label"]).to start_with("Ca 1 · Vào")
    expect(response.parsed_body["ranking"].map { |r| r["weight_grams"] }).to eq([5000,3000])
    expect(response.body).not_to include("0912345678", "0987654321", "manager_visit_id", "session_key")
    # Simulate pre-0.1.41 prizes for a reused seat where the old guest cannot
    # be resolved. A stale auto result also stays visible pending review.
    t.reload
    old_manual = {"seat"=>1,"recipient"=>"Khách cũ chưa xác định","confirmed_at"=>Time.current.iso8601}
    old_auto = {"result"=>{"seat"=>1,"fish_count"=>2},"token"=>"old-stale-token","confirmed_at"=>Time.current.iso8601}
    t.update!(manual_award_results:t.manual_award_results.merge("old-custom"=>old_manual),
      confirmed_auto_awards:t.confirmed_auto_awards.merge("most"=>old_auto))
    success(p,"batch_release",{visit_ids:[replacement.id],confirm_release:true,confirm_unpaid:true})
    success(p,"receive",{seat:1,plan_id:plan.id,tournament_id:t.id,guest_name:"Khách thứ ba",fee_mode:"base"})
    third = p.visits.find_by!(seat:1,status:"open")
    expect(t.reload.manual_award_results["old-custom"]).to eq(old_manual.merge("session_key"=>"legacy-seat:1"))
    expect(t.confirmed_auto_awards["most"]).to include("legacy_review"=>true)
    expect(t.confirmed_auto_awards["most"]["result"]).to eq(old_auto["result"].merge("session_key"=>"legacy-seat:1"))
    expect(t.weighings.where(manager_visit_id:third.id).count).to eq(0)
    get "/giai-dau/#{t.id}.json"
    old = response.parsed_body["awards"].find { |a| a["key"] == "old-custom" }
    expect(old["result"]["recipient"]).to eq("Khách cũ chưa xác định")
    expect(old["result"]["public_angler"]).not_to eq("Khách thứ ba")
    expect(old["result"]["session_label"]).to eq("Lượt cũ chưa xác định giờ")
    held = response.parsed_body["awards"].find { |a| a["key"] == "most" }
    expect(held).to include("needs_reconfirm"=>true, "confirmed"=>false)
    expect(held["result"]["fish_count"]).to eq(2)
    sign_in(other_owner)
    get "/giai-dau/#{t.id}.json", params: { manager_pond_id: pond.id }
    expect(response.status).to eq(404)
  end

  it "shares reserved seats, snapshots a program fee and reconciles actual cash and noncash award credits once" do
    sign_in(owner)
    SiteSetting.sorae_giai_dau_manager_only = true
    pond = pond_for(owner, "finance-program")
    p = activate(pond)
    _, product, plan = catalog(p, 20_000)
    local = ->(time) { time.in_time_zone("Asia/Ho_Chi_Minh").strftime("%Y-%m-%dT%H:%M") }
    post "/giai-dau/create.json", params: { manager_pond_id: pond.id, tournament: {
      mode: "live", program_kind: "tournament", recording_mode: "flexible",
      title: "Giải doanh thu", pond_name: pond.name, address: pond.address, capacity: "45",
      fishing_type: "Câu đài", starts_at: local.call(1.hour.ago), ends_at: local.call(2.hours.from_now),
    } }
    expect(response.status).to eq(201), response.body
    t = SoraeTournaments::Tournament.find(response.parsed_body["id"])
    success(p,"save_program_finance",{tournament_id:t.id,fee_mode:"surcharge",surcharge:50_000,budget:1_000_000})
    success(p,"book",{seat:1,tournament_id:t.id,guest_name:"Khách riêng",arrival_at:local.call(10.minutes.from_now)})
    booking=p.bookings.last
    expect(t.seat_assignments.find_by!(seat:1)).to have_attributes(reserved:true,reservation_name:nil)
    success(p,"move_booking",{booking_id:booking.id,seat:2})
    expect(t.seat_assignments.find_by!(seat:1).reserved?).to eq(false)
    expect(t.seat_assignments.find_by!(seat:2).reserved?).to eq(true)
    post "/giai-dau/#{t.id}/transition.json", params:{target:"running"}
    expect(response.status).to eq(200)
    success(p,"receive",{seat:2,booking_id:booking.id,plan_id:plan.id,fee_mode:"preset"})
    v=p.visits.last
    expect(v.active_lines.where(kind:"event_fee").sum(:unit_price)).to eq(50_000)
    expect(t.seat_assignments.find_by!(seat:2)).to have_attributes(reserved:false,occupied:true)
    success(p,"add_service",{visit_id:v.id,product_id:product.id,quantity:1})
    success(p,"pay",{visit_id:v.id,amount:200_000,payment_method:"cash"})
    expense={tournament_id:t.id,category:"award",name:"Thưởng tổng kết",reference:"manual-award-test",amount:80_000,credit_amount:50_000,visit_id:v.id,payment_method:"cash"}
    key,rev=SecureRandom.uuid,p.reload.revision
    2.times { success(p,"add_expense",expense,key:key,revision:rev) }
    expect(p.expenses.where(reference:"manual-award-test").count).to eq(1)
    expect(v.reload).to have_attributes(paid_amount:200_000,award_credit:50_000,status:"open")
    expect(v.balance).to eq(120_000)
    command(p,"add_expense",expense)
    expect(response.status).to eq(422)
    success(p,"add_income",{tournament_id:t.id,category:"sponsor",name:"Tài trợ",amount:150_000,payment_method:"transfer",reference:"sponsor-1"})
    get "#{base}/ponds/#{pond.id}/finance.json",params:{tournament_id:t.id}
    expect(response.status).to eq(200)
    expect(response.parsed_body["summary"]).to include(
      "billed"=>370_000,"event_fee"=>50_000,"payment_received"=>200_000,"other_income"=>150_000,
      "received"=>350_000,"expense_value"=>80_000,"credit_offset"=>50_000,
      "cash_expense"=>30_000,"cash_net"=>320_000,"receivable"=>120_000)
    success(p,"release",{visit_id:v.id,confirm_unpaid:true})
    success(p,"pay",{visit_id:v.id,amount:120_000,payment_method:"transfer"})
    expect(v.reload.status).to eq("paid")
    success(p,"void_expense",{expense_id:p.expenses.first.id,reason:"Bản ghi chi sai"})
    expect(v.reload).to have_attributes(status:"released",award_credit:0,paid_amount:320_000)
    expect(v.balance).to eq(50_000)
    get "#{base}/ponds/#{pond.id}/finance.csv",params:{tournament_id:t.id}
    expect(response.status).to eq(200)
    expect(response.body).to include("Cấn trừ")
    get "/giai-dau/#{t.id}.json"
    expect(response.parsed_body["can_manage"]).to eq(false)
    expect(response.body).not_to include("Khách riêng","manual-award-test","award_credit","cash_net")
    sign_in(other_owner)
    get "#{base}/ponds/#{pond.id}/finance.json",params:{tournament_id:t.id}
    expect(response.status).to eq(404)
  end

  it "adds a multi-item cart atomically and retains visit clocks, phone and prior price" do
    sign_in(owner)
    p=activate(pond_for(owner,"batch-040"))
    cat, product, plan=catalog(p,10_000)
    success(p,"save_product",{category_id:cat.id,name:"Cơm",price:35_000,unit:"Suất",active:true})
    food=p.products.find_by!(name:"Cơm")
    now=Time.current.in_time_zone("Asia/Ho_Chi_Minh")
    success(p,"receive",{seat:1,plan_id:plan.id,guest_name:"Anh Cường",guest_phone:"0912345678",
      started_at:(now-5.minutes).strftime("%Y-%m-%dT%H:%M"),ends_at:(now+5.hours).strftime("%Y-%m-%dT%H:%M"),fee_mode:"base"})
    v=p.visits.last
    key,rev=SecureRandom.uuid,p.reload.revision
    batch={visit_id:v.id,items:[{product_id:product.id,quantity:2},{product_id:food.id,quantity:1}]}
    2.times { success(p,"add_services",batch,key:key,revision:rev) }
    expect(v.active_lines.where(kind:"service").count).to eq(2)
    expect(v.balance).to eq(355_000)
    command(p,"add_services",{visit_id:v.id,items:[{product_id:product.id,quantity:1},{product_id:99999999,quantity:1}]})
    expect(response.status).to eq(404)
    expect(v.active_lines.where(kind:"service").count).to eq(2)
    expect(v.reload.guest_phone).to eq("0912345678")
  end

  it "uses one cash entry for a deposit, rejects overlapping reservations, and credits the visit" do
    sign_in(owner)
    p = activate(pond_for(owner, "calendar041"))
    _, _, plan = catalog(p)
    now = Time.current.in_time_zone("Asia/Ho_Chi_Minh").change(sec: 0)
    a = (now + 5.minutes).strftime("%Y-%m-%dT%H:%M")
    b = (now + 6.hours).strftime("%Y-%m-%dT%H:%M")
    payload = { seat: 1, plan_id: plan.id, arrival_at: a, ends_at: b, guest_name: "Anh Cường", deposit_amount: 50_000, payment_method: "cash" }
    key = SecureRandom.uuid
    rev = p.reload.revision
    success(p, "book_calendar", payload, key: key, revision: rev)
    success(p, "book_calendar", payload, key: key, revision: rev)
    expect(p.incomes.sum(:amount)).to eq(50_000)
    command(p, "book_calendar", payload)
    expect(response.status).to eq(422)
    success(p, "receive", { seat: 1, booking_id: p.bookings.first.id, plan_id: plan.id, payment_method: "cash", paid_now: true })
    v = p.visits.first
    expect(v.deposit_credit).to eq(50_000)
    expect(v.paid_amount).to eq(250_000)
    expect(v.balance).to eq(0)
  end

  it "allocates installment debt receipts once and never treats debt reductions as cash" do
    sign_in(owner)
    p = activate(pond_for(owner, "debt041"))
    success(p, "save_customer", { name: "Anh Cường", active: true })
    c = p.customers.first
    success(p, "customer_debt_adjust", { customer_id: c.id, target: 120_000, reason: "Nợ cũ" })
    success(p, "customer_debt_pay", { customer_id: c.id, amount: 50_000, payment_method: "cash" })
    success(p, "customer_debt_adjust", { customer_id: c.id, target: 20_000, reason: "Miễn giảm" })
    expect(p.manual_debts.first.balance).to eq(20_000)
    expect(p.incomes.sum(:amount)).to eq(50_000)
    success(p, "customer_debt_pay", { customer_id: c.id, amount: 20_000, payment_method: "transfer" })
    expect(p.manual_debts.first.balance).to eq(0)
    expect(p.incomes.sum(:amount)).to eq(70_000)
  end

  it "updates retained fish stock and settles the negotiated wholesale price without double cash" do
    sign_in(owner)
    p = activate(pond_for(owner, "fish041"))
    success(p, "save_fish_type", { name: "Chép", buy_price: 30_000, wholesale_price: 40_000, retail_price: 50_000, buy_active: true })
    f = p.fish_types.first
    success(p, "fish_document", { kind: "buy", mode: "trang", items: [{ fish_type_id: f.id, kg: "10.250", price: 30_000 }], settle: "cash" })
    expect(f.reload.stock_grams).to eq(10_250)
    expect(f.stock_cost).to eq(307_500)
    expect(p.expenses.sum(:amount)).to eq(307_500)
    success(p, "fish_document", { kind: "sell", mode: "wholesale", items: [{ fish_type_id: f.id, kg: "5.250", price: 40_000 }], final_total: 200_000, reason: "Thỏa thuận", settle: "transfer", paid: 100_000 })
    doc = p.fish_documents.order(:id).last
    expect(f.reload.stock_grams).to eq(5_000)
    expect(f.stock_cost).to eq(150_000)
    expect(doc.balance).to eq(100_000)
    key = SecureRandom.uuid
    rev = p.reload.revision
    payload = { document_id: doc.id, amount: 100_000, payment_method: "cash" }
    success(p, "fish_settlement", payload, key: key, revision: rev)
    success(p, "fish_settlement", payload, key: key, revision: rev)
    expect(doc.reload.balance).to eq(0)
    expect(p.incomes.sum(:amount)).to eq(200_000)
  end

  it "keeps closing snapshots and rejects another owner's business report" do
    sign_in(owner)
    p = activate(pond_for(owner, "close041"))
    day = Time.current.in_time_zone("Asia/Ho_Chi_Minh").to_date.iso8601
    success(p, "close_day", { day: day, confirmed: true })
    command(p, "close_day", { day: day, confirmed: true })
    expect(response.status).to eq(422)
    expect(p.day_closes.count).to eq(1)
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/business.json"
    expect(response.status).to eq(404)
  end

  it "releases ordinary active and expired visits in one command without collecting their balances" do
    sign_in(owner)
    p = activate(pond_for(owner, "return042"))
    _, _, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id, paid_now: true, payment_method: "cash" })
    success(p, "receive", { seat: 2, plan_id: plan.id, guest_name: "Còn nợ" })
    success(p, "receive", { seat: 3, plan_id: plan.id })
    a, b, c = p.visits.order(:seat).to_a
    rev = p.reload.revision
    key = SecureRandom.uuid
    payload = { visit_ids: [a.id, b.id], confirm_release: true, confirm_unpaid: true }
    command(p, "batch_release", payload.merge(confirm_unpaid: false))
    expect(response.status).to eq(422)
    expect(a.reload.status).to eq("open")
    expect(b.reload.status).to eq("open")
    command(p, "batch_release", payload.merge(visit_ids: [a.id, 999999999]))
    expect(response.status).to eq(422)
    expect(a.reload.status).to eq("open")
    success(p, "batch_release", payload, revision: rev, key: key)
    success(p, "batch_release", payload, revision: rev, key: key)
    expect(a.reload.status).to eq("paid")
    expect(b.reload.status).to eq("released")
    expect(b.balance).to eq(300_000)
    expect(b.payments.count).to eq(0)
    expect(c.reload.status).to eq("open")
    success(p, "release_unpaid", { visit_id: c.id, confirm_unpaid: true })
    expect(c.reload.status).to eq("released")
    expect(c.payments.count).to eq(0)
    expect(a.payments.sum(:amount)).to eq(300_000)
    expect(p.events.where(operation: "batch_release").count).to eq(1)
    success(p, "receive", { seat: 2, plan_id: plan.id })
    expect(p.visits.where(seat: 2, status: "open").first.balance).to eq(300_000)
    expect(b.reload.balance).to eq(300_000)
  end

  it "collects current and old visit invoices atomically and idempotently with an unnamed payer" do
    sign_in(owner)
    p = activate(pond_for(owner, "pay042"))
    _, _, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id, guest_name: "Anh A" })
    success(p, "receive", { seat: 2, plan_id: plan.id, guest_name: "Anh B" })
    a, b = p.visits.order(:seat).to_a
    success(p, "release_unpaid", { visit_id: b.id, confirm_unpaid: true })
    items = [{ visit_id: a.id, amount: 300_000, expected_balance: 300_000 },
             { visit_id: b.id, amount: 100_000, expected_balance: 300_000 }]
    payload = { items: items, payer_visit_id: "", payment_method: "transfer" }
    command(p, "batch_pay", payload.merge(items: [items[0], items[1].merge(amount: 300_001)]))
    expect(response.status).to eq(422)
    expect(a.payments.count).to eq(0)
    expect(b.payments.count).to eq(0)
    command(p, "batch_pay", payload.merge(items: [items[0], items[1].merge(expected_balance: 1)]))
    expect(response.status).to eq(409)
    command(p, "batch_pay", payload.merge(items: [items[0], items[0]]))
    expect(response.status).to eq(422)
    command(p, "batch_pay", payload.merge(items: [items[0], items[1].merge(visit_id: 999999999)]))
    expect(response.status).to eq(422)
    expect(a.payments.count).to eq(0)
    key = SecureRandom.uuid
    rev = p.reload.revision
    2.times { success(p, "batch_pay", payload, revision: rev, key: key) }
    expect(a.reload.status).to eq("open")
    expect(a.balance).to eq(0)
    expect(b.reload.status).to eq("released")
    expect(b.balance).to eq(200_000)
    expect(a.guest_name).to eq("Anh A")
    expect(b.guest_name).to eq("Anh B")
    expect(a.payments.sum(:amount) + b.payments.sum(:amount)).to eq(400_000)
    expect(a.payments.first.note).to be_nil
    expect(p.incomes.sum(:amount)).to eq(0)
    expect(p.events.where(operation: "batch_pay").count).to eq(1)
    day = Time.current.in_time_zone("Asia/Ho_Chi_Minh").to_date.iso8601
    get "#{base}/ponds/#{p.pond_id}/finance.json", params: { from: day, to: day }
    expect(response.status).to eq(200)
    expect(response.parsed_body["summary"]["payment_received"]).to eq(400_000)
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { filter: "active" }
    expect(response.status).to eq(200)
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to eq([a.id])
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { filter: "debt" }
    expect(response.status).to eq(200)
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to eq([b.id])
    expect(response.parsed_body["active_due"]).to eq(0)
    expect(response.parsed_body["debt"]).to eq(200_000)
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { q: "##{b.id}" }
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to eq([b.id])
    get "#{base}/ponds/#{p.pond_id}/billing/#{b.id}.json"
    expect(response.parsed_body["payments"].sum { |r| r["amount"] }).to eq(100_000)
    success(p, "batch_pay", { items: [{ visit_id: b.id, amount: 200_000, expected_balance: 200_000 }], payer_visit_id: a.id, payment_method: "cash" })
    expect(b.reload.status).to eq("paid")
    expect(b.payments.sum(:amount)).to eq(300_000)
    expect(b.payments.order(:id).last.note).to include("Anh A")
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/billing.json"
    expect(response.status).to eq(404)
    get "#{base}/ponds/#{p.pond_id}/billing/#{b.id}.json"
    expect(response.status).to eq(404)
    command(p, "batch_pay", payload)
    expect(response.status).to eq(404)
  end

  it "limits the recent board to two Vietnam calendar days but retains open seats and all debt" do
    sign_in(owner)
    p = activate(pond_for(owner, "recent0410"))
    _, _, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id })
    success(p, "receive", { seat: 2, plan_id: plan.id })
    success(p, "receive", { seat: 3, plan_id: plan.id })
    a, b, c = p.visits.order(:seat).to_a
    success(p, "release_unpaid", { visit_id: b.id, confirm_unpaid: true })
    success(p, "release_unpaid", { visit_id: c.id, confirm_unpaid: true })
    day = Time.current.in_time_zone("Asia/Ho_Chi_Minh").beginning_of_day
    a.update_columns(started_at: day - 3.days, ends_at: day + 5.hours)
    b.update_columns(started_at: day - 4.days, closed_at: day - 3.days)
    c.update_columns(started_at: day - 2.days, closed_at: day - 1.minute)
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { period: "recent" }
    expect(response.status).to eq(200)
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to eq([a.id, c.id])
    expect(response.parsed_body["debt"]).to eq(600_000)
    expect(response.parsed_body["today"]).to eq(day.to_date.iso8601)
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { filter: "debt", period: "all" }
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to match_array([b.id, c.id])
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { q: "##{b.id}", period: "all" }
    expect(response.parsed_body["rows"].map { |v| v["id"] }).to eq([b.id])
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/billing.json", params: { period: "recent" }
    expect(response.status).to eq(404)
  end

  it "rejects a batch release containing a seat protected by a running program" do
    sign_in(owner)
    p = activate(pond_for(owner, "protected042"))
    _, _, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id })
    success(p, "receive", { seat: 2, plan_id: plan.id })
    a, b = p.visits.order(:seat).to_a
    # The bridge guard is independent of any changes to the Live plugin.
    allow(SoraeManager::TournamentBridge).to receive(:event_scope).and_call_original
    scope = double("program scope")
    running = double("running program", status: "running")
    assignments = double("assignments")
    allow(assignments).to receive(:booked).and_return(assignments)
    allow(assignments).to receive(:pluck).with(:seat).and_return([2])
    allow(running).to receive(:seat_assignments).and_return(assignments)
    allow(scope).to receive(:where).with(deleted_at: nil, status: %w[open closed running settling]).and_return(scope)
    allow(scope).to receive(:order).with(:id).and_return(scope)
    allow(scope).to receive(:lock).and_return(scope)
    allow(scope).to receive(:to_a).and_return([running])
    allow(SoraeManager::TournamentBridge).to receive(:event_scope).and_return(scope)
    command(p, "batch_release", { visit_ids: [a.id, b.id], confirm_release: true, confirm_unpaid: true })
    expect(response.status).to eq(422)
    expect(a.reload.status).to eq("open")
    expect(b.reload.status).to eq("open")
    expect(a.payments.count + b.payments.count).to eq(0)
  end

  it "records everyday rung credit and excess exactly once without a tournament, preserves the open seat and logs gifts" do
    sign_in(owner)
    p = activate(pond_for(owner, "reward043"))
    _, product, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id })
    v = p.visits.last
    success(p, "add_service", { visit_id: v.id, product_id: product.id, quantity: 2 })
    expect(v.reload.balance).to eq(330_000)
    payload = { visit_id: v.id, kind: "cash", amount: 500_000, expected_balance: 330_000,
      mode: "offset", payout_method: "transfer", confirmed: true }
    key, revision = SecureRandom.uuid, p.reload.revision
    success(p, "grant_visit_reward", payload, key: key, revision: revision)
    success(p, "grant_visit_reward", payload, key: key, revision: revision)
    expect(p.expenses.count).to eq(1)
    expense = p.expenses.last
    expect(expense.slice(:amount, :credit_amount, :payment_method, :visit_id).values).to eq([500_000, 330_000, "transfer", v.id])
    expect(expense.cash_amount).to eq(170_000)
    expect(v.reload.balance).to eq(0)
    expect(v.status).to eq("open")
    expect(v.payments.count).to eq(0)
    success(p, "grant_visit_reward", { visit_id: v.id, kind: "gift", gift_name: "2 con gà" })
    expect(p.expenses.count).to eq(1)
    expect(v.reload.balance).to eq(0)
    get "#{base}/ponds/#{p.pond_id}/billing/#{v.id}.json", params: { page: 1 }
    expect(response.status).to eq(200)
    expect(response.parsed_body["rewards"]).to include("total" => 500_000, "offset" => 330_000, "cash" => 170_000, "gift_count" => 1)
    get "#{base}/ponds/#{p.pond_id}/visits/#{v.id}/history.json", params: { filter: "reward" }
    expect(response.status).to eq(200)
    expect(response.parsed_body["entries"].length).to eq(2)
    expect(response.parsed_body["entries"].map { |r| r["actor_id"] }).to all(eq(owner.id))
    expect(SoraeManager::Presenter.new(p).totals(SoraeManager::Presenter.new(p).today)[:expenses]).to eq(170_000)
    success(p, "void_expense", { expense_id: expense.id, reason: "Nhập nhầm" })
    expect(v.reload.balance).to eq(330_000)
    expect(v.status).to eq("open")
  end

  it "handles reward on paid and partly paid visits and rejects unconfirmed or stale requests" do
    sign_in(owner)
    p = activate(pond_for(owner, "rewardpaid043"))
    _, _, plan = catalog(p)
    success(p, "receive", { seat: 1, plan_id: plan.id })
    v = p.visits.last
    success(p, "pay", { visit_id: v.id, amount: 100_000, payment_method: "cash" })
    reward = { visit_id: v.id, kind: "cash", amount: 50_000, mode: "offset", expected_balance: 200_000, payout_method: "cash", confirmed: false }
    command(p, "grant_visit_reward", reward)
    expect(response.status).to eq(422)
    expect(p.expenses.count).to eq(0)
    command(p, "grant_visit_reward", reward.merge(confirmed: true, expected_balance: 199_000))
    expect(response.status).to eq(409)
    success(p, "grant_visit_reward", reward.merge(confirmed: true))
    expect(v.reload.balance).to eq(150_000)
    expect(p.expenses.last.cash_amount).to eq(0)
    success(p, "pay", { visit_id: v.id, amount: 150_000, payment_method: "cash" })
    success(p, "grant_visit_reward", reward.merge(confirmed: true, expected_balance: 0))
    expect(p.expenses.last.cash_amount).to eq(50_000)
    expect(p.expenses.last.credit_amount).to eq(0)
    expect(v.reload.status).to eq("open")
    expect(v.paid_amount).to eq(250_000)
    success(p, "release", { visit_id: v.id })
    success(p, "receive", { seat: 1, plan_id: plan.id })
    second = p.visits.last
    get "#{base}/ponds/#{p.pond_id}/visits/#{second.id}/history.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body["rewards"]["total"]).to eq(0)
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/visits/#{v.id}/history.json"
    expect(response.status).to eq(404)
  end

  it "keeps old features on, new ones off and protects shared pond data" do
    sign_in(owner)
    pond = pond_for(owner,"optional-v044")
    p = activate(pond)
    state = response.parsed_body
    expect(state["extension"]["enabled"]).to include("inventory"=>false,"flip"=>false,"ring"=>false,"services"=>true)
    success(p,"save_member",{username: viewer.username,permissions: ["record_catch"]})
    sign_in(viewer)
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body["staff_limited"]).to eq(true)
    expect(response.parsed_body.keys & %w[customers summary debts products fish_documents day_closes]).to be_empty
    get "#{base}/ponds/#{pond.id}/billing.json"
    expect(response.status).to eq(403)
    get "#{base}/ponds/#{pond.id}/report.json"
    expect(response.status).to eq(403)
    command(p,"save_modules",{module: "inventory",enabled: true})
    expect(response.status).to eq(403)
    sign_in(owner)
    success(p,"remove_member",{member_id: p.members.first.id})
    sign_in(viewer)
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.status).to eq(403)
  end

  it "exposes 0441 settings for owners and persists toggle/order without granting staff settings access" do
    sign_in(owner)
    pond = pond_for(owner,"settings-v0441")
    p = activate(pond)
    extension = response.parsed_body.fetch("extension")
    expect(extension).to include("release"=>"0.4.5","owner"=>true,"members"=>[])
    expect(extension.fetch("enabled").keys.sort).to eq(SoraeManager::ModulePolicy::DEFAULTS.keys.sort)
    expect(extension.fetch("nav")).to eq(SoraeManager::ModulePolicy::NAV)
    expect(extension.fetch("quick")).to eq(SoraeManager::ModulePolicy::QUICK)
    expect(success(p,"save_modules",{module: "inventory",enabled: true}).dig("extension","enabled","inventory")).to eq(true)
    order = extension.fetch("nav").reverse
    expect(success(p,"order_modules",{group: "nav",order: order}).dig("extension","nav")).to eq(order)
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.parsed_body.dig("extension","nav")).to eq(order)
    expect(response.parsed_body.dig("extension","enabled","inventory")).to eq(true)
    success(p,"save_member",{username: viewer.username,permissions: ["full_read","record_catch"]})
    member = p.members.first
    expect(response.parsed_body.dig("extension","members",0,"username")).to eq(viewer.username)
    sign_in(viewer)
    get "#{base}/ponds/#{pond.id}.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body.fetch("extension")).to include("owner"=>false,"members"=>[],"staff_actions"=>[])
    %w[save_modules order_modules save_member remove_member configure].each do |op|
      command(p,op,{})
      expect(response.status).to eq(403)
    end
    sign_in(owner)
    success(p,"remove_member",{member_id: member.id})
    expect(response.parsed_body.dig("extension","members")).to be_empty
  end

  it "creates a configured pond without a second activation and does not overwrite an existing profile" do
    sign_in(owner)
    post "#{base}/ponds.json",params:{name:"Hồ mới 045",address:"Hà Nội",seat_count:72,warning_minutes:30}
    expect(response.status).to eq(201)
    p = SoraeManager::Profile.find_by!(pond_id:response.parsed_body.fetch("pond_id"))
    expect(p.seat_count).to eq(72)
    expect(p.warning_minutes).to eq(30)
    post "#{base}/ponds.json",params:{name:"Hồ mới 045",address:"Hà Nội",seat_count:12,warning_minutes:15}
    expect(response.status).to eq(201)
    expect(p.reload.seat_count).to eq(72)
  end

  it "shares the hidden quick layout, protects required actions and rejects staff configuration" do
    sign_in(owner)
    p=activate(pond_for(owner,"quick-045"))
    success(p,"save_quick_visibility",{key:"service",hidden:true})
    command(p,"save_quick_visibility",{key:"pay",hidden:true})
    expect(response.status).to eq(422)
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["1"][:permissions]})
    sign_in(viewer)
    get "#{base}/ponds/#{p.pond_id}.json"
    expect(response.parsed_body.dig("extension","hidden_quick")).to eq(["service"])
    command(p,"save_quick_visibility",{key:"service",hidden:false})
    expect(response.status).to eq(403)
  end

  it "includes ordinary unweighed reports in daily totals and keeps cross-pond catalog IDs scoped" do
    sign_in(owner)
    p=activate(pond_for(owner,"fish-045"))
    other=activate(pond_for(owner,"fish-045-other"))
    catalog(p)
    success(p,"save_fish_catalog",{name:"Trắm đen",catalog_group:"black",unit:"head",active:true})
    success(other,"save_fish_catalog",{name:"Cá chép",catalog_group:"carp",unit:"gram",active:true})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    v=p.visits.first
    f=p.fish_types.first
    data=success(p,"record_catch",{visit_id:v.id,fish_type_id:f.id,quantity:3})
    expect(data.dig("extension","today","catches")).to include(a_hash_including("name"=>"Trắm đen","units"=>3,"outcome"=>"reported"))
    command(p,"record_catch",{visit_id:v.id,fish_type_id:other.fish_types.first.id,quantity:1})
    expect(response.status).to eq(404)
    success(p,"save_fish_catalog",{id:f.id,name:f.name,catalog_group:"black",unit:"head",active:false})
    command(p,"record_catch",{visit_id:v.id,fish_type_id:f.id,quantity:1})
    expect(response.status).to eq(404)
    expect(v.catches.count).to eq(1)
  end

  it "does not expose global finances to operational and cashier levels" do
    sign_in(owner)
    p=activate(pond_for(owner,"level-045"))
    catalog(p)
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["2"][:permissions]})
    sign_in(viewer)
    get "#{base}/ponds/#{p.pond_id}.json"
    expect(response.parsed_body["staff_limited"]).to eq(true)
    expect(response.parsed_body["visits"].first).not_to have_key("balance")
    expect(response.parsed_body).not_to have_key("summary")
    command(p,"pay",{visit_id:p.visits.first.id,amount:1,payment_method:"cash"})
    expect(response.status).to eq(403)
    get "#{base}/ponds/#{p.pond_id}/report.json"
    expect(response.status).to eq(403)
    sign_in(owner)
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["3"][:permissions]})
    sign_in(viewer)
    get "#{base}/ponds/#{p.pond_id}.json"
    expect(response.parsed_body["visits"].first.fetch("balance")).to eq(300000)
    expect(response.parsed_body).not_to have_key("summary")
    get "#{base}/ponds/#{p.pond_id}/report.json"
    expect(response.status).to eq(403)
  end

  it "snapshots flip rates and offsets only real outstanding debt without new cash income" do
    sign_in(owner)
    p = activate(pond_for(owner,"flip-v044"))
    catalog(p)
    success(p,"save_modules",{module: "inventory",enabled: true})
    success(p,"save_modules",{module: "flip",enabled: true})
    success(p,"save_fish_type",{name: "Trắm đen bú bình",buy_price: 0,wholesale_price: 0,retail_price: 0,buy_active: true})
    f = p.fish_types.first
    success(p,"inventory_type",{fish_type_id: f.id,unit: "head",low_stock: 2})
    success(p,"inventory_reconcile",{fish_type_id: f.id,lake: 20,trang: 0,reason: "Tồn đầu kỳ"})
    success(p,"save_reward_rule",{kind: "flip",fish_type_id: f.id,name: "Bú bình",amount: 350000,priority: 0,active: true})
    rule = p.reward_rules.first
    success(p,"receive",{seat: 1,plan_id: p.plans.first.id})
    v = p.visits.first
    success(p,"managed_catch",{visit_id: v.id,fish_type_id: f.id,quantity: 1,outcome: "flip"})
    r = p.fish_movements.find_by!(kind: "catch")
    success(p,"save_reward_rule",{id: rule.id,kind: "flip",fish_type_id: f.id,name: "Giá mới",amount: 500000,priority: 0,active: true})
    success(p,"claim_reward",{movement_id: r.id,reward_rule_id: rule.id})
    reward = p.reward_claims.first
    expect(reward.amount).to eq(350000)
    expect(p.expenses.count).to eq(0)
    success(p,"settle_reward",{claim_id: reward.id,amount: 300000,method: "offset",confirmed: true})
    expect(v.reload.balance).to eq(0)
    expect(reward.reload.balance).to eq(50000)
    expect(p.expenses.first.cash_amount).to eq(0)
    success(p,"settle_reward",{claim_id: reward.id,amount: 50000,method: "cash",confirmed: true})
    expect(reward.reload.balance).to eq(0)
    expect(p.expenses.sum("amount - credit_amount")).to eq(50000)
    expect(v.reload.paid_amount).to eq(0)
    expect(p.fish_movements.where(fish_type_id: f.id).sum(:lake_delta)).to eq(20)
    command(p,"void_expense",{expense_id: p.expenses.first.id,reason: "Test bypass"})
    expect(response.status).to eq(422)
  end

  it "records bồi dates, keeps unknown kg pending, and refuses duplicate ring codes" do
    sign_in(owner)
    p = activate(pond_for(owner,"ring-v044"))
    catalog(p)
    %w[inventory ring].each { |m| success(p,"save_modules",{module: m,enabled: true}) }
    success(p,"save_fish_type",{name: "Cá chép",buy_price: 0,wholesale_price: 0,retail_price: 0,buy_active: true})
    f = p.fish_types.first
    success(p,"inventory_type",{fish_type_id: f.id,unit: "gram",low_stock: 0})
    success(p,"inventory_reconcile",{fish_type_id: f.id,lake: 100000,trang: 0,reason: "Đầu kỳ"})
    success(p,"inventory_stock",{fish_type_id: f.id,kind: "external",units: 50000,total: 200000,settle: "later"})
    expect(p.fish_documents.last.occurred_at).to be_present
    expect(p.expenses.count).to eq(0)
    success(p,"save_reward_rule",{kind: "ring",name: "Khuyên đỏ",amount: 0,gift_name: "1 túi cám",priority: 0,unique_code: true,active: true})
    success(p,"receive",{seat: 1,plan_id: p.plans.first.id})
    v=p.visits.first
    success(p,"managed_catch",{visit_id: v.id,fish_type_id: f.id,outcome: "pending"})
    r=p.fish_movements.where(kind: "catch").last
    expect(r.units).to be_nil
    expect(p.fish_movements.sum(:lake_delta)).to eq(150000)
    success(p,"resolve_fish",{movement_id: r.id,outcome: "keep",grams: 3000})
    expect(p.fish_movements.sum(:lake_delta)).to eq(147000)
    rule=p.reward_rules.first
    success(p,"claim_reward",{movement_id: r.id,reward_rule_id: rule.id,code: "R1"})
    command(p,"claim_reward",{movement_id: r.id,reward_rule_id: rule.id,code: "r1"})
    expect(response.status).to eq(422)
    expect(p.reward_claims.count).to eq(1)
  end

  it "persists visible layout separately from business switches and protects both sets of core actions" do
    sign_in(owner)
    p=activate(pond_for(owner,"layout-046"))
    other=activate(pond_for(owner,"layout-046-other"))
    nav=SoraeManager::ModulePolicy::NAV
    quick=SoraeManager::ModulePolicy::QUICK
    data=success(p,"save_layout",{group:"nav",order:nav.reverse,hidden:["services"]})
    expect(data.dig("extension","release")).to eq("0.4.11")
    expect(data.dig("extension","nav")).to eq(nav.reverse)
    expect(data.dig("extension","hidden_nav")).to eq(["services"])
    expect(data.dig("extension","enabled","services")).to eq(true)
    expect(SoraeManager::ModulePolicy.hidden_nav(other.reload)).to eq([])
    command(p,"save_layout",{group:"nav",order:nav,hidden:["settings"]})
    expect(response.status).to eq(422)
    command(p,"save_layout",{group:"quick",order:quick,hidden:["pay"]})
    expect(response.status).to eq(422)
    command(p,"save_layout",{group:"quick",order:quick+["pay"],hidden:[]})
    expect(response.status).to eq(422)
    success(p,"save_layout",{group:"quick",order:quick,hidden:["service"]})
    success(p,"save_overview_mode",{mode:"compact"})
    command(p,"save_overview_mode",{mode:"invalid"})
    expect(response.status).to eq(422)
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["1"][:permissions]})
    sign_in(viewer)
    get "#{base}/list.json"
    expect(response.parsed_body["user_id"]).to eq(viewer.id)
    get "#{base}/ponds/#{p.pond_id}.json"
    expect(response.parsed_body.dig("extension","hidden_nav")).to eq(["services"])
    expect(response.parsed_body.dig("extension","hidden_quick")).to eq(["service"])
    expect(response.parsed_body.dig("extension","overview_mode")).to eq("compact")
    expect(response.parsed_body["staff_limited"]).to eq(true)
    command(p,"save_layout",{group:"nav",order:nav,hidden:[]})
    expect(response.status).to eq(403)
    command(p,"save_overview_mode",{mode:"always"})
    expect(response.status).to eq(403)
    sign_in(owner)
    success(p,"save_layout",{group:"nav",order:nav,hidden:[]})
    expect(SoraeManager::ModulePolicy.hidden_nav(p.reload)).to eq([])
    expect(SoraeManager::ModulePolicy.order(p,"nav",nav)).to eq(nav)
  end
  it "v047 stores a per-user default pond and rejects an inaccessible pond" do
    sign_in(owner)
    p = activate(pond_for(owner,"default-047"))
    foreign_pond = pond_for(other_owner,"foreign-047")
    post "#{base}/default-pond.json", params: {pond_id:p.pond_id}
    expect(response.status).to eq(200)
    get "#{base}/list.json"
    expect(response.parsed_body["default_pond_id"]).to eq(p.pond_id.to_s)
    post "#{base}/default-pond.json", params: {pond_id:foreign_pond.id}
    expect(response.status).to eq(404)
  end

  it "v047 records flip once and preserves the excess reward as payable" do
    sign_in(owner)
    p = activate(pond_for(owner,"quick-047"))
    catalog(p)
    %w[inventory flip].each { |m| success(p,"save_modules",{module:m,enabled:true}) }
    success(p,"save_fish_type",{name:"Trắm đen",buy_price:0,wholesale_price:0,retail_price:0,buy_active:true})
    f=p.fish_types.first
    success(p,"inventory_type",{fish_type_id:f.id,unit:"head",low_stock:0})
    success(p,"inventory_reconcile",{fish_type_id:f.id,lake:20,trang:0,reason:"Đầu kỳ"})
    success(p,"save_reward_rule",{kind:"flip",fish_type_id:f.id,name:"Bú bình",amount:350000,priority:0,active:true})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    v=p.visits.first
    success(p,"quick_reward",{visit_id:v.id,kind:"flip",fish_type_id:f.id,quantity:1,reward_rule_id:p.reward_rules.first.id,method:"offset",confirmed:true})
    expect(v.catches.count).to eq(1)
    expect(p.fish_movements.sum(:lake_delta)).to eq(20)
    expect(v.reload.balance).to eq(0)
    expect(p.reward_claims.first.balance).to eq(50000)
    expect(p.expenses.sum("amount-credit_amount")).to eq(0)
    command(p,"quick_reward",{visit_id:v.id,kind:"flip",fish_type_id:f.id,catch_id:v.catches.first.id,reward_rule_id:p.reward_rules.first.id,method:"later"})
    expect(response.status).to eq(422)
    expect(v.catches.count).to eq(1)
    expect(p.reward_claims.count).to eq(1)
  end

  it "v047 preserves seat history after a return and a second visit" do
    sign_in(owner)
    p=activate(pond_for(owner,"history-047"))
    catalog(p)
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    first=p.visits.first
    success(p,"release_unpaid",{visit_id:first.id,confirm_unpaid:true})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    get "#{base}/ponds/#{p.pond_id}/seats/1/history.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body["visits"].map { |v| v["id"] }).to match_array(p.visits.pluck(:id))
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/seats/1/history.json"
    expect(response.status).not_to eq(200)
  end

  it "v048 corrects a historical catch in place and denies a limited account" do
    sign_in(owner)
    p=activate(pond_for(owner,"edit-048"))
    catalog(p)
    success(p,"save_fish_catalog",{name:"Cá chép",catalog_group:"carp",unit:"gram",active:true})
    f=p.fish_types.first
    success(p,"receive",{seat:1,plan_id:p.plans.first.id,guest_name:"Anh A"})
    v=p.visits.first
    success(p,"record_catch",{visit_id:v.id,fish_type_id:f.id,quantity:1})
    c=v.catches.first
    at=c.occurred_at.in_time_zone("Asia/Ho_Chi_Minh").strftime("%Y-%m-%dT%H:%M")
    success(p,"release_unpaid",{visit_id:v.id,confirm_unpaid:true})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id,guest_name:"Anh B"})
    payload={catch_id:c.id,seat:1,fish_type_id:f.id,quantity:2,occurred_at:at,reason:"Nhập thiếu"}
    data=success(p,"edit_catch",payload)
    expect(c.reload.visit_id).to eq(v.id)
    expect(c.quantity).to eq(2)
    expect(v.catches.count).to eq(1)
    expect(data.dig("extension","daily_log","rows").find { |r| r["id"]==c.id }["guest"]).to eq("Anh A")
    expect(p.events.last.details.dig("before","quantity")).to eq(1)
    expect(p.events.last.details.dig("after","quantity")).to eq(2)
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["1"][:permissions]})
    sign_in(viewer)
    command(p,"edit_catch",payload.merge(quantity:3))
    expect(response.status).to eq(403)
    expect(c.reload.quantity).to eq(2)
  end

  it "v048 only books actual payout of outstanding everyday reward, including after the visit closes" do
    sign_in(owner)
    p=activate(pond_for(owner,"reward-048"))
    catalog(p)
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    v=p.visits.first
    success(p,"grant_visit_reward",{visit_id:v.id,kind:"cash",amount:350000,mode:"offset",payout_method:"later",expected_balance:300000,confirmed:true})
    claim=p.reward_claims.find_by!(kind:"rung")
    expect(v.reload.balance).to eq(0)
    expect(claim.balance).to eq(50000)
    expect(p.expenses.sum("amount-credit_amount")).to eq(0)
    success(p,"release",{visit_id:v.id})
    key=SecureRandom.uuid
    rev=p.reload.revision
    payload={claim_id:claim.id,amount:50000,method:"cash",confirmed:true}
    success(p,"settle_reward",payload,key:key,revision:rev)
    success(p,"settle_reward",payload,key:key,revision:rev)
    expect(claim.reload.balance).to eq(0)
    expect(p.expenses.sum("amount-credit_amount")).to eq(50000)
    expect(p.expenses.pluck(:actor_id).uniq).to eq([owner.id])
    command(p,"settle_reward",payload)
    expect(response.status).to eq(422)
    expect(p.expenses.sum("amount-credit_amount")).to eq(50000)
  end

  it "v048 previews applicable prices by species and returns the actual finance actor" do
    sign_in(owner)
    p=activate(pond_for(owner,"rates-048"))
    catalog(p)
    %w[inventory flip ring].each { |m| success(p,"save_modules",{module:m,enabled:true}) }
    %w[Trắm Cá].each { |n| success(p,"save_fish_catalog",{name:n,catalog_group:"other",unit:"gram",active:true}) }
    f=p.fish_types.first
    other=p.fish_types.last
    success(p,"save_reward_rule",{kind:"flip",fish_type_id:f.id,name:"Giá A",amount:350000,priority:0,active:true})
    success(p,"save_reward_rule",{kind:"flip",fish_type_id:other.id,name:"Giá B",amount:500000,priority:0,active:true})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    v=p.visits.first
    get "#{base}/ponds/#{p.pond_id}/reward-options.json", params:{visit_id:v.id,fish_type_id:f.id,kind:"flip"}
    expect(response.status).to eq(200)
    expect(response.parsed_body["rules"].map { |r| r["name"] }).to eq(["Giá A"])
    success(p,"pay",{visit_id:v.id,amount:300000,payment_method:"cash"})
    success(p,"add_income",{name:"Thu khác",category:"other",amount:25000,payment_method:"cash"})
    get "#{base}/ponds/#{p.pond_id}/finance.json", params:{actor:owner.id}
    expect(response.status).to eq(200)
    expect(response.parsed_body["payments"].first["actor"]).to eq(owner.username)
    expect(response.parsed_body["incomes"].first["actor"]).to eq(owner.username)
    expect(response.parsed_body["staff_totals"].find { |r| r["actor_id"]==owner.id }["received"]).to eq(325000)
    sign_in(other_owner)
    get "#{base}/ponds/#{p.pond_id}/reward-options.json", params:{visit_id:v.id,fish_type_id:f.id,kind:"flip"}
    expect(response.status).not_to eq(200)
  end

  it "v049 retains stable fish groups, protects used fish and denies delegated catalog deletion" do
    sign_in(owner)
    p=activate(pond_for(owner,"catalog-049"))
    data=success(p,"save_fish_group",{name:"Trắm lớn",color:"purple"})
    group=data.dig("extension","fish_groups").find { |g| g["name"]=="Trắm lớn" }
    success(p,"save_fish_catalog",{name:"Hugo",catalog_group:group["id"],unit:"head",active:true})
    f=p.fish_types.find_by!(name:"Hugo")
    success(p,"save_fish_group",{group_id:group["id"],name:"Trắm chuyên",color:"teal"})
    expect(f.reload.catalog_group).to eq(group["id"])
    command(p,"delete_fish_group",{group_id:group["id"]})
    expect(response.status).to eq(422)
    success(p,"save_member",{username:viewer.username,permissions:SoraeManager::ModulePolicy.levels["5"][:permissions]})
    sign_in(viewer)
    command(p,"delete_fish_catalog",{fish_type_id:f.id})
    expect(response.status).to eq(403)
    sign_in(owner)
    success(p,"delete_fish_catalog",{fish_type_id:f.id})
    expect(p.fish_types.exists?(f.id)).to eq(false)
    success(p,"delete_fish_group",{group_id:group["id"]})
  end

  it "v049 tracks physical rings independently of payout and permits a returned ring to win again" do
    sign_in(owner)
    p=activate(pond_for(owner,"ring-049"))
    catalog(p)
    %w[inventory ring].each { |m| success(p,"save_modules",{module:m,enabled:true}) }
    success(p,"save_fish_catalog",{name:"Trắm Hugo",catalog_group:"black",unit:"head",active:true})
    f=p.fish_types.find_by!(name:"Trắm Hugo")
    success(p,"save_reward_rule",{kind:"ring",name:"Khuyên đỏ",amount:50000,priority:0,active:true,fish_group_ids:["black"],track_stock:true})
    rule=p.reward_rules.last
    success(p,"ring_stock",{reward_rule_id:rule.id,action:"add_lake",quantity:1,note:"Đầu kỳ"})
    success(p,"receive",{seat:1,plan_id:p.plans.first.id})
    v=p.visits.first
    payload={visit_id:v.id,kind:"ring",fish_type_id:f.id,quantity:1,reward_rule_id:rule.id,method:"later",ring_outcome:"returned"}
    success(p,"quick_reward",payload)
    expect(p.ring_movements.sum(:lake_delta)).to eq(1)
    success(p,"quick_reward",payload.merge(ring_outcome:"remove"))
    expect(p.reward_claims.where(kind:"ring").count).to eq(2)
    expect(p.ring_movements.sum(:lake_delta)).to eq(0)
    expect(p.ring_movements.sum(:store_delta)).to eq(1)
    command(p,"quick_reward",payload)
    expect(response.status).to eq(422)
    expect(p.reward_claims.where(kind:"ring").count).to eq(2)
    expect(p.expenses.count).to eq(0)
    success(p,"ring_stock",{reward_rule_id:rule.id,action:"attach",quantity:1,note:"Gắn lại"})
    expect(p.ring_movements.sum(:lake_delta)).to eq(1)
    expect(p.ring_movements.sum(:store_delta)).to eq(0)
  end

  it "v049 archives used session rates and moves rates out of a deleted group" do
    sign_in(owner)
    p=activate(pond_for(owner,"plan-049"))
    data=success(p,"save_plan_group",{name:"Ngày bồi",color:"teal"})
    group=data["plan_groups"].first
    success(p,"save_plan",{name:"Ca 5h",minutes:300,price:250000,active:true,group_id:group["id"]})
    plan=p.plans.last
    success(p,"receive",{seat:1,plan_id:plan.id})
    success(p,"delete_plan_group",{group_id:group["id"]})
    success(p,"delete_plan",{plan_id:plan.id})
    expect(plan.reload.active).to eq(false)
    expect(p.visits.first.lines.first.unit_price).to eq(250000)
  end


  it "0415 restricts reset and purge to administrators, verifies the exact name and scopes data" do
    sign_in(owner)
    a = pond_for(owner, "lifecycle-a")
    pa = activate(a)
    catalog(pa)
    success(pa, "save_customer", { name: "Khách A", active: true })
    sign_in(other_owner)
    b = pond_for(other_owner, "lifecycle-b")
    pb = activate(b)
    catalog(pb)
    success(pb, "save_customer", { name: "Khách B", active: true })
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "purge", confirmation: a.name }
    expect(response.status).to eq(403)
    sign_in(owner)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "reset", confirmation: a.name }
    expect(response.status).to eq(403)
    sign_in(admin)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "purge", confirmation: "wrong" }
    expect(response.status).to eq(422)
    expect(pa.customers.count).to eq(1)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "reset", confirmation: a.name }
    expect(response.status).to eq(200), response.body
    expect(pa.customers.count).to eq(0)
    expect(pa.plans.count).to eq(1)
    expect(pb.customers.count).to eq(1)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "purge", confirmation: a.name }
    expect(response.status).to eq(200), response.body
    expect(SoraeTournaments::Pond.exists?(a.id)).to eq(false)
    expect(SoraeManager::Profile.exists?(pa.id)).to eq(false)
    expect(pb.customers.count).to eq(1)
    expect(SoraeManager::AdminAudit.where(pond_id: a.id).pluck(:operation)).to include("reset", "purge")
  end

  it "0415 separates hidden state, archives for 15 days, and cancels purge on restore" do
    sign_in(owner)
    a = pond_for(owner, "archive-a")
    p = activate(a)
    success(p, "save_customer", { name: "Khách giữ lại", active: true })
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "hide" }
    expect(response.status).to eq(200)
    expect(a.reload.manager_hidden).to eq(true)
    expect(p.reload.archived_at).to be_nil
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "show" }
    expect(response.status).to eq(200)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "archive" }
    expect(response.status).to eq(200)
    expect(p.reload.purge_at).to be_within(2.seconds).of(p.archived_at + 15.days)
    old_deadline = p.purge_at
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "restore" }
    expect(response.status).to eq(200)
    expect(p.reload.purge_at).to be_nil
    SoraeManager::PondLifecycle.process_archive!(a.id, now: old_deadline + 1.hour)
    expect(p.customers.count).to eq(1)
    post "#{base}/ponds/#{a.id}/lifecycle.json", params: { operation: "archive" }
    expect(response.status).to eq(200)
    SoraeManager::PondLifecycle.process_archive!(a.id, now: p.reload.purge_at + 1.hour)
    expect(SoraeTournaments::Pond.exists?(a.id)).to eq(false)
    expect(SoraeManager::Customer.where(profile_id: p.id)).to be_empty
  end

  it "v0417 retains the historical fish journal after closing a visit and filters by day, seat, weight and species" do
    sign_in(owner)
    p = activate(pond_for(owner,"journal-0417"))
    catalog(p)
    success(p,"receive",{seat:1,plan_id:p.plans.first.id,guest_name:"Anh A"})
    v = p.visits.first
    success(p,"record_catch",{visit_id:v.id,species:"Cá chép",quantity:1,grams:2000})
    success(p,"record_catch",{visit_id:v.id,species:"Cá rô",quantity:2})
    v.catches.update_all(occurred_at:3.days.ago)
    p.fish_movements.where(kind:"catch").update_all(occurred_at:3.days.ago)
    day = SoraeManager::Presenter.new(p).today - 3
    success(p,"release_unpaid",{visit_id:v.id,confirm_unpaid:true})
    path = "#{base}/ponds/#{p.pond_id}/catch-log.json"
    get path, params: {day:day.iso8601}
    expect(response.status).to eq(200)
    expect(response.parsed_body).to include("fish_count"=>3,"grams"=>2000,"seats"=>1,"unweighed"=>2)
    get path, params: {day:day.iso8601,seat:1,weighed:"yes",species:"Cá chép"}
    expect(response.parsed_body["rows"]).to contain_exactly(a_hash_including("species"=>"Cá chép","guest"=>"Anh A","grams"=>2000))
    get path, params: {day:day.iso8601,seat:2}
    expect(response.parsed_body["rows"]).to be_empty
    success(p,"save_member",{username:viewer.username,permissions:["record_catch"]})
    sign_in(viewer)
    get path
    expect(response.status).not_to eq(200)
  end

end
