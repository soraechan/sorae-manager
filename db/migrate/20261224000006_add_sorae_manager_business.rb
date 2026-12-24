# frozen_string_literal: true
class AddSoraeManagerBusiness < ActiveRecord::Migration[7.2]
  def up
    add_column :sorae_manager_profiles, :archived_at, :datetime
    add_column :sorae_manager_bookings, :ends_at, :datetime
    add_column :sorae_manager_bookings, :plan_id, :bigint
    add_column :sorae_manager_bookings, :guest_phone, :string, limit: 40
    add_column :sorae_manager_bookings, :deposit_amount, :bigint, default: 0, null: false
    add_column :sorae_manager_bookings, :deposit_method, :string, limit: 20
    add_column :sorae_manager_bookings, :checked_in_visit_id, :bigint
    # Legacy reservations (including tournament ones) keep their original unique rule.
    remove_index :sorae_manager_bookings, name: "sm_one_booking"
    add_index :sorae_manager_bookings, [:profile_id, :seat], unique: true, where: "status = 'reserved' AND ends_at IS NULL", name: "sm_one_booking"
    add_index :sorae_manager_bookings, [:profile_id,:seat,:arrival_at,:ends_at], name: "sm_booking_calendar"
    add_check_constraint :sorae_manager_bookings, "deposit_amount >= 0 AND (ends_at IS NULL OR ends_at > arrival_at)", name: "sm_booking_041"
    %i[deposit_credit fish_credit debt_waiver].each do |column|
      add_column :sorae_manager_visits, column, :bigint, default: 0, null: false
    end
    add_check_constraint :sorae_manager_visits, "deposit_credit >= 0 AND fish_credit >= 0 AND debt_waiver >= 0", name: "sm_visit_041_credits"
    remove_check_constraint :sorae_manager_lines, name: "sm_line_limits"
    add_check_constraint :sorae_manager_lines, "kind IN ('fishing','service','event_fee','fish_sale') AND quantity BETWEEN 1 AND 1000 AND unit_price BETWEEN 0 AND 100000000", name: "sm_line_limits"

    create_table :sorae_manager_manual_debts do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :customer, null: false, foreign_key: { to_table: :sorae_manager_customers }
      t.bigint :amount, null: false
      t.bigint :paid, null: false, default: 0
      t.bigint :waived, null: false, default: 0
      t.string :reason, null: false, limit: 250
      t.timestamps
    end
    add_check_constraint :sorae_manager_manual_debts, "amount > 0 AND paid >= 0 AND waived >= 0 AND paid + waived <= amount", name: "sm_manual_debt_limits"

    create_table :sorae_manager_day_closes do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.date :business_day, null: false
      t.bigint :actor_id, null: false
      t.jsonb :snapshot, null: false
      t.timestamps
    end
    add_index :sorae_manager_day_closes, [:profile_id,:business_day], unique: true, name: "sm_day_closed_once"

    create_table :sorae_manager_fish_types do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.string :name, null: false, limit: 80
      t.bigint :buy_price, null: false, default: 0
      t.bigint :wholesale_price, null: false, default: 0
      t.bigint :retail_price, null: false, default: 0
      t.boolean :buy_active, null: false, default: true
      t.bigint :stock_grams, null: false, default: 0
      t.bigint :stock_cost, null: false, default: 0
      t.timestamps
    end
    add_index :sorae_manager_fish_types, "profile_id, lower(name)", unique: true, name: "sm_fish_type_name"
    add_check_constraint :sorae_manager_fish_types, "buy_price >= 0 AND wholesale_price >= 0 AND retail_price >= 0 AND stock_grams >= 0 AND stock_cost >= 0", name: "sm_fish_type_limits"

    create_table :sorae_manager_fish_documents do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :visit, foreign_key: { to_table: :sorae_manager_visits }
      t.bigint :customer_id
      t.bigint :tournament_id
      t.bigint :actor_id, null: false
      t.string :kind, null: false, limit: 20
      t.string :mode, limit: 20
      t.string :party, limit: 120
      t.jsonb :items, null: false, default: []
      t.bigint :extra, default: 0, null: false
      t.bigint :original_total, default: 0, null: false
      t.bigint :total, default: 0, null: false
      t.bigint :cost, default: 0, null: false
      t.bigint :cash_settled, default: 0, null: false
      t.bigint :offset_amount, default: 0, null: false
      t.bigint :invoice_amount, default: 0, null: false
      t.string :reason, limit: 250
      t.text :note
      t.string :attachment_ref, limit: 500
      t.timestamps
    end
    add_index :sorae_manager_fish_documents, [:profile_id,:created_at], name: "sm_fish_doc_date"
    add_check_constraint :sorae_manager_fish_documents, "kind IN ('stock','buy','sell','adjust') AND total >= 0 AND cash_settled >= 0 AND offset_amount >= 0 AND invoice_amount >= 0 AND cash_settled + offset_amount + invoice_amount <= total AND cost >= 0", name: "sm_fish_document_limits"
    create_table :sorae_manager_fish_settlements do |t|
      t.references :fish_document, null: false, foreign_key: { to_table: :sorae_manager_fish_documents }
      t.bigint :actor_id, null: false
      t.bigint :amount, null: false
      t.string :method, null: false, limit: 20
      t.bigint :income_id
      t.bigint :expense_id
      t.timestamps
    end
    add_check_constraint :sorae_manager_fish_settlements, "amount > 0 AND method IN ('cash','transfer','other','offset','invoice')", name: "sm_fish_settlement_limits"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restore a verified backup; do not drop accounting history."
  end
end
