# frozen_string_literal: true
class Manager048 < ActiveRecord::Migration[7.2]
  def change
    # Everyday reward liabilities have no fish movement/rule; existing rows unchanged.
    change_column_null :sorae_manager_reward_claims, :reward_rule_id, true
    change_column_null :sorae_manager_reward_claims, :fish_movement_id, true
    add_check_constraint :sorae_manager_reward_claims, "(kind = 'rung' AND reward_rule_id IS NULL AND fish_movement_id IS NULL) OR (kind IN ('flip','ring') AND reward_rule_id IS NOT NULL AND fish_movement_id IS NOT NULL)", name: "sm_reward_claim_source"
    [:sorae_manager_payments, :sorae_manager_incomes, :sorae_manager_expenses].each { |table| add_column table, :image_ids, :jsonb, default: [], null: false }
    [:sorae_manager_incomes, :sorae_manager_expenses].each do |table|
      add_column table, :actor_id, :bigint
      add_index table, [:profile_id, :actor_id]
    end
    reversible do |dir|
      dir.up do
        { "expenses"=>["expense_id",%w[add_expense grant_visit_reward settle_reward quick_reward]], "incomes"=>["income_id",%w[add_income]] }.each do |table,(key,ops)|
          execute <<~SQL
            UPDATE sorae_manager_#{table} ledger
            SET actor_id = audit.actor_id
            FROM (
              SELECT profile_id, details->>'#{key}' AS ledger_id, MIN(actor_id) AS actor_id
              FROM sorae_manager_events
              WHERE operation IN (#{ops.map { |op| "'#{op}'" }.join(",")}) AND details->>'#{key}' IS NOT NULL
              GROUP BY profile_id,details->>'#{key}'
              HAVING COUNT(DISTINCT actor_id)=1
            ) audit
            WHERE ledger.profile_id=audit.profile_id AND ledger.id::text=audit.ledger_id AND ledger.actor_id IS NULL
          SQL
        end
      end
    end
  end
end
