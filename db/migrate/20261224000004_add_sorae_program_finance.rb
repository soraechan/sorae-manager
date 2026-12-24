# frozen_string_literal: true
class AddSoraeProgramFinance < ActiveRecord::Migration[7.2]
  def up
    create_table :sorae_manager_program_finances do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :tournament_id, null: false
      t.string :fee_mode, null: false, default: "base", limit: 20
      t.bigint :surcharge, null: false, default: 0
      t.bigint :budget, null: false, default: 0
      t.timestamps
    end
    add_index :sorae_manager_program_finances, [:profile_id,:tournament_id], unique: true, name: "sm_program_finance_once"
    add_check_constraint :sorae_manager_program_finances, "fee_mode IN ('base','surcharge','free') AND surcharge BETWEEN 0 AND 100000000 AND budget BETWEEN 0 AND 100000000000 AND ((fee_mode='surcharge' AND surcharge>0) OR (fee_mode<>'surcharge' AND surcharge=0))", name: "sm_program_finance_limits"

    add_column :sorae_manager_visits, :award_credit, :bigint, default: 0, null: false
    add_check_constraint :sorae_manager_visits, "award_credit >= 0", name: "sm_award_credit_nonnegative"
    remove_check_constraint :sorae_manager_lines, name: "sm_line_limits"
    add_check_constraint :sorae_manager_lines, "kind IN ('fishing','service','event_fee') AND quantity BETWEEN 1 AND 1000 AND unit_price BETWEEN 0 AND 100000000", name: "sm_line_limits"
    # 0.2.0 extras have no source_id or time minutes, unlike plan snapshots.
    execute <<~SQL
      UPDATE sorae_manager_lines SET kind='event_fee'
      WHERE kind='fishing' AND source_id IS NULL AND minutes IS NULL AND name LIKE 'Phí giải: %'
      AND EXISTS (SELECT 1 FROM sorae_manager_tournament_visits tv WHERE tv.visit_id=sorae_manager_lines.visit_id)
    SQL

    add_column :sorae_manager_expenses, :tournament_id, :bigint
    add_column :sorae_manager_expenses, :category, :string, default: "other", null: false, limit: 20
    add_column :sorae_manager_expenses, :payment_method, :string, default: "other", null: false, limit: 20
    add_column :sorae_manager_expenses, :reference, :string, limit: 120
    add_column :sorae_manager_expenses, :credit_amount, :bigint, default: 0, null: false
    add_reference :sorae_manager_expenses, :visit, foreign_key: { to_table: :sorae_manager_visits }
    add_check_constraint :sorae_manager_expenses, "credit_amount BETWEEN 0 AND amount AND (credit_amount=0 OR (visit_id IS NOT NULL AND tournament_id IS NOT NULL AND category IN ('award','rung','gift'))) AND payment_method IN ('cash','transfer','other') AND category IN ('other','stock','fish','labor','utilities','award','rung','gift','event')", name: "sm_expense_finance_limits"
    add_index :sorae_manager_expenses, [:profile_id,:tournament_id,:spent_at], name: "sm_program_expenses_date"
    add_index :sorae_manager_expenses, [:profile_id,:tournament_id,:reference], unique: true, where: "voided_at IS NULL AND tournament_id IS NOT NULL AND reference IS NOT NULL", name: "sm_expense_reference_once"

    create_table :sorae_manager_incomes do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :tournament_id
      t.string :name, null: false, limit: 120
      t.string :category, null: false, limit: 20
      t.bigint :amount, null: false
      t.string :payment_method, null: false, limit: 20
      t.string :reference, limit: 120
      t.text :note
      t.datetime :received_at, null: false
      t.datetime :voided_at
      t.timestamps
    end
    add_check_constraint :sorae_manager_incomes, "amount BETWEEN 1 AND 1000000000 AND category IN ('sponsor','other') AND payment_method IN ('cash','transfer','other')", name: "sm_income_limits"
    add_index :sorae_manager_incomes, [:profile_id,:tournament_id,:received_at], name: "sm_program_incomes_date"
    add_index :sorae_manager_incomes, [:profile_id,:tournament_id,:reference], unique: true, where: "voided_at IS NULL AND tournament_id IS NOT NULL AND reference IS NOT NULL", name: "sm_income_reference_once"

    add_column :sorae_manager_bookings, :tournament_id, :bigint
    add_index :sorae_manager_bookings, [:tournament_id,:seat], where: "status='reserved' AND tournament_id IS NOT NULL", name: "sm_program_reservations"
  end
  def down
    raise ActiveRecord::IrreversibleMigration, "Financial ledger and prize credits must be preserved; restore a verified backup."
  end
end
