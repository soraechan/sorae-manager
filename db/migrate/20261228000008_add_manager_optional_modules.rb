# frozen_string_literal: true
class AddManagerOptionalModules < ActiveRecord::Migration[7.2]
  def up
    add_column :sorae_manager_profiles, :module_settings, :jsonb, null: false, default: {}
    add_column :sorae_manager_fish_types, :tracking_unit, :string, limit: 8
    add_column :sorae_manager_fish_types, :inventory_ready, :boolean, default: false, null: false
    add_column :sorae_manager_fish_types, :low_stock, :bigint, default: 0, null: false
    add_column :sorae_manager_fish_documents, :occurred_at, :datetime
    create_table :sorae_manager_members do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :user_id, null: false
      t.jsonb :permissions, null: false, default: []
      t.timestamps
    end
    add_index :sorae_manager_members, [:profile_id, :user_id], unique: true, name: "sm_member_once"
    add_index :sorae_manager_members, :user_id
    create_table :sorae_manager_fish_movements do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :fish_type, null: false, foreign_key: { to_table: :sorae_manager_fish_types }
      t.bigint :visit_id
      t.bigint :catch_id
      t.bigint :actor_id, null: false
      t.bigint :source_id
      t.string :kind, null: false, limit: 24
      t.string :unit, null: false, limit: 8
      t.bigint :units
      t.bigint :weight_grams
      t.bigint :lake_delta, null: false, default: 0
      t.bigint :trang_delta, null: false, default: 0
      t.string :outcome, limit: 20
      t.jsonb :reward_snapshot, null: false, default: []
      t.datetime :occurred_at, null: false
      t.text :note
      t.timestamps
    end
    add_index :sorae_manager_fish_movements, [:profile_id, :occurred_at], name: "sm_movement_date"
    add_index :sorae_manager_fish_movements, [:fish_type_id, :id], name: "sm_movement_type"
    add_index :sorae_manager_fish_movements, :catch_id, unique: true, where: "catch_id IS NOT NULL", name: "sm_managed_catch_once"
    create_table :sorae_manager_reward_rules do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :fish_type_id
      t.string :kind, null: false, limit: 12
      t.string :name, null: false, limit: 120
      t.bigint :amount, null: false, default: 0
      t.string :gift_name, limit: 250
      t.boolean :active, null: false, default: true
      t.jsonb :schedule, null: false, default: {}
      t.integer :priority, null: false, default: 0
      t.integer :limit_count
      t.boolean :unique_code, null: false, default: false
      t.timestamps
    end
    create_table :sorae_manager_reward_claims do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.references :reward_rule, null: false, foreign_key: { to_table: :sorae_manager_reward_rules }
      t.references :fish_movement, null: false, foreign_key: { to_table: :sorae_manager_fish_movements }
      t.bigint :visit_id, null: false
      t.bigint :actor_id, null: false
      t.string :kind, null: false, limit: 12
      t.string :name, null: false, limit: 120
      t.integer :quantity, null: false, default: 1
      t.bigint :amount, null: false
      t.bigint :credit, null: false, default: 0
      t.bigint :paid, null: false, default: 0
      t.string :gift_name, limit: 250
      t.datetime :gift_delivered_at
      t.string :code, limit: 100
      t.string :proof, limit: 500
      t.jsonb :rule_snapshot, null: false, default: {}
      t.datetime :voided_at
      t.timestamps
    end
    add_index :sorae_manager_reward_claims, [:fish_movement_id, :reward_rule_id], unique: true, where: "voided_at IS NULL AND code IS NULL", name: "sm_reward_claim_once"
    add_index :sorae_manager_reward_claims, [:profile_id, :code], unique: true, where: "code IS NOT NULL AND voided_at IS NULL", name: "sm_ring_code_once"
    add_check_constraint :sorae_manager_reward_claims, "quantity > 0 AND amount >= 0 AND credit >= 0 AND paid >= 0 AND credit + paid <= amount", name: "sm_reward_claim_balance"
  end
  def down
    raise ActiveRecord::IrreversibleMigration, "Restore a verified backup to preserve inventory and reward history."
  end
end
