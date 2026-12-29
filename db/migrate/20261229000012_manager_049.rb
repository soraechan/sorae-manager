# frozen_string_literal: true
class Manager049 < ActiveRecord::Migration[7.2]
  def change
    add_column :sorae_manager_reward_rules, :fish_group_ids, :jsonb, default: [], null: false
    add_column :sorae_manager_reward_rules, :track_stock, :boolean, default: false, null: false
    add_column :sorae_manager_reward_rules, :sample_image_id, :bigint
    create_table :sorae_manager_ring_movements do |t|
      t.bigint :profile_id, null: false
      t.bigint :reward_rule_id, null: false
      t.bigint :reward_claim_id
      t.bigint :actor_id, null: false
      t.string :action, null: false, limit: 24
      t.integer :quantity, null: false
      t.integer :lake_delta, null: false, default: 0
      t.integer :store_delta, null: false, default: 0
      t.string :note, limit: 500
      t.datetime :occurred_at, null: false
      t.timestamps
    end
    add_index :sorae_manager_ring_movements, [:profile_id,:reward_rule_id], name: "sm_ring_stock_rule"
    add_index :sorae_manager_ring_movements, :reward_claim_id
    add_foreign_key :sorae_manager_ring_movements, :sorae_manager_profiles, column: :profile_id
    add_foreign_key :sorae_manager_ring_movements, :sorae_manager_reward_rules, column: :reward_rule_id
    add_foreign_key :sorae_manager_ring_movements, :sorae_manager_reward_claims, column: :reward_claim_id
    add_check_constraint :sorae_manager_ring_movements, "quantity > 0", name: "sm_ring_movement_quantity"
  end
end
