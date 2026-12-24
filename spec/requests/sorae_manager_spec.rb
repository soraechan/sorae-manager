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

  it "requires exact group membership even for an admin and denies other owners' data" do
    pond = pond_for(owner, "alpha")
    sign_in(viewer)
    get "#{base}/list.json"
    expect(response.status).to eq(403)
    sign_in(admin)
    get "#{base}/list.json"
    expect(response.status).to eq(403)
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
end
