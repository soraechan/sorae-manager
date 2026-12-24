# frozen_string_literal: true
class AddSoraeManagerIntegration < ActiveRecord::Migration[7.2]
  def up
    remove_check_constraint :sorae_manager_visits, name: "sm_visit_state"
    add_check_constraint :sorae_manager_visits, "status IN ('open','paid','released','cancelled') AND seat BETWEEN 1 AND 500 AND ends_at > started_at AND subtotal >= 0 AND discount >= 0 AND paid_amount >= 0", name: "sm_visit_state"
    create_table :sorae_manager_payments do |t|
      t.references :visit, null: false, foreign_key: { to_table: :sorae_manager_visits }
      t.bigint :amount, null: false
      t.string :payment_method, null: false, limit: 20
      t.datetime :paid_at, null: false
      t.bigint :actor_id
      t.text :note
      t.timestamps
    end
    add_check_constraint :sorae_manager_payments, "amount > 0 AND payment_method IN ('cash','transfer','other')", name: "sm_payment_valid"
    add_index :sorae_manager_payments, :paid_at
    execute <<~SQL
      INSERT INTO sorae_manager_payments (visit_id,amount,payment_method,paid_at,note,created_at,updated_at)
      SELECT id,paid_amount,CASE WHEN payment_method IN ('cash','transfer','other') THEN payment_method ELSE 'other' END,
      COALESCE(closed_at,updated_at),payment_note,COALESCE(closed_at,updated_at),COALESCE(closed_at,updated_at)
      FROM sorae_manager_visits WHERE status='paid' AND paid_amount > 0
    SQL
    create_table :sorae_manager_tournament_visits do |t|
      t.references :visit, null: false, foreign_key: { to_table: :sorae_manager_visits }
      t.bigint :tournament_id, null: false
      t.integer :seat, null: false
      t.datetime :released_at
      t.timestamps
    end
    add_index :sorae_manager_tournament_visits, [:visit_id,:tournament_id], unique: true, name: "sm_tournament_visit_unique"
    add_index :sorae_manager_tournament_visits, [:tournament_id,:seat], unique: true, where: "released_at IS NULL", name: "sm_tournament_seat_unique"
    add_index :sorae_manager_tournament_visits, :visit_id, unique: true, where: "released_at IS NULL", name: "sm_one_event_per_visit"
  end
  def down
    raise ActiveRecord::IrreversibleMigration, "Payments and tournament links must be preserved. Restore a verified backup."
  end
end
