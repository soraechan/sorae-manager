# frozen_string_literal: true

class CreateSoraeManager < ActiveRecord::Migration[7.2]
  def up
    # The Live plugin owns sorae_fishing_ponds. Do not modify its schema.
    create_table :sorae_manager_profiles do |t|
      t.bigint :pond_id, null: false
      t.integer :seat_count, null: false, default: 45
      t.integer :warning_minutes, null: false, default: 15
      t.bigint :revision, null: false, default: 0
      t.timestamps
    end
    add_index :sorae_manager_profiles, :pond_id, unique: true
    add_check_constraint :sorae_manager_profiles, "seat_count BETWEEN 1 AND 500 AND warning_minutes BETWEEN 1 AND 180", name: "sm_profile_limits"

    create_table :sorae_manager_categories do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.string :name, null: false, limit: 80
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :sorae_manager_categories, "profile_id, lower(name)", unique: true, name: "sm_category_name"

    create_table :sorae_manager_products do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :category, null: false, foreign_key: { to_table: :sorae_manager_categories }
      t.string :name, null: false, limit: 120
      t.string :unit, null: false, limit: 40
      t.bigint :price, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :sorae_manager_products, "profile_id, category_id, lower(name)", unique: true, name: "sm_product_name"
    add_check_constraint :sorae_manager_products, "price BETWEEN 0 AND 100000000", name: "sm_product_price"

    create_table :sorae_manager_plans do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.string :name, null: false, limit: 100
      t.integer :minutes, null: false
      t.bigint :price, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :sorae_manager_plans, "profile_id, lower(name)", unique: true, name: "sm_plan_name"
    add_check_constraint :sorae_manager_plans, "minutes BETWEEN 1 AND 1440 AND price BETWEEN 0 AND 100000000", name: "sm_plan_limits"

    create_table :sorae_manager_customers do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.string :name, null: false, limit: 120
      t.string :phone, limit: 40
      t.string :tier, limit: 60
      t.text :note
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :sorae_manager_customers, [:profile_id, :phone]

    create_table :sorae_manager_bookings do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :customer, foreign_key: { to_table: :sorae_manager_customers }
      t.integer :seat, null: false
      t.string :guest_name, limit: 120
      t.datetime :arrival_at, null: false
      t.string :status, null: false, default: "reserved", limit: 20
      t.text :note
      t.timestamps
    end
    add_index :sorae_manager_bookings, [:profile_id, :seat], unique: true, where: "status = 'reserved'", name: "sm_one_booking"
    add_check_constraint :sorae_manager_bookings, "status IN ('reserved','checked_in','cancelled') AND seat BETWEEN 1 AND 500", name: "sm_booking_state"

    create_table :sorae_manager_visits do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :customer, foreign_key: { to_table: :sorae_manager_customers }
      t.integer :seat, null: false
      t.integer :initial_seat, null: false
      t.string :guest_name, limit: 120
      t.datetime :started_at, null: false
      t.datetime :ends_at, null: false
      t.datetime :closed_at
      t.string :status, null: false, default: "open", limit: 20
      t.bigint :subtotal, null: false, default: 0
      t.bigint :discount, null: false, default: 0
      t.bigint :paid_amount, null: false, default: 0
      t.string :payment_method, limit: 20
      t.text :payment_note
      t.text :note
      t.timestamps
    end
    add_index :sorae_manager_visits, [:profile_id, :seat], unique: true, where: "status = 'open'", name: "sm_one_open_visit"
    add_index :sorae_manager_visits, [:profile_id, :closed_at]
    add_check_constraint :sorae_manager_visits, "status IN ('open','paid','cancelled') AND seat BETWEEN 1 AND 500 AND ends_at > started_at AND subtotal >= 0 AND discount >= 0 AND paid_amount >= 0", name: "sm_visit_state"

    create_table :sorae_manager_lines do |t|
      t.references :visit, null: false, foreign_key: { to_table: :sorae_manager_visits }
      t.string :kind, null: false, limit: 12
      t.string :name, null: false, limit: 120
      t.string :category_name, limit: 80
      t.string :unit, null: false, limit: 40
      t.bigint :unit_price, null: false
      t.integer :quantity, null: false
      t.bigint :source_id
      t.integer :minutes
      t.datetime :voided_at
      t.bigint :voided_by_id
      t.string :void_reason, limit: 250
      t.timestamps
    end
    add_check_constraint :sorae_manager_lines, "kind IN ('fishing','service') AND quantity BETWEEN 1 AND 1000 AND unit_price BETWEEN 0 AND 100000000", name: "sm_line_limits"

    create_table :sorae_manager_catches do |t|
      t.references :visit, null: false, foreign_key: { to_table: :sorae_manager_visits }
      t.integer :quantity, null: false
      t.integer :grams
      t.string :species, limit: 80
      t.text :note
      t.datetime :voided_at
      t.timestamps
    end
    add_check_constraint :sorae_manager_catches, "quantity BETWEEN 1 AND 1000 AND (grams IS NULL OR grams BETWEEN 1 AND 1000000)", name: "sm_catch_limits"

    create_table :sorae_manager_expenses do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.string :name, null: false, limit: 120
      t.bigint :amount, null: false
      t.datetime :spent_at, null: false
      t.text :note
      t.datetime :voided_at
      t.timestamps
    end
    add_index :sorae_manager_expenses, [:profile_id, :spent_at]
    add_check_constraint :sorae_manager_expenses, "amount BETWEEN 1 AND 1000000000", name: "sm_expense_limits"

    create_table :sorae_manager_events do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :actor_id, null: false
      t.string :request_key, null: false, limit: 36
      t.string :operation, null: false, limit: 30
      t.string :fingerprint, null: false, limit: 64
      t.jsonb :details, null: false, default: {}
      t.timestamps
    end
    add_index :sorae_manager_events, [:profile_id, :request_key], unique: true, name: "sm_request_once"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Preserve Sorae Manager receipts and accounting history; restore a verified backup instead."
  end
end
