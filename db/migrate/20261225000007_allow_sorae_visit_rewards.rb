# frozen_string_literal: true

class AllowSoraeVisitRewards < ActiveRecord::Migration[7.2]
  def up
    # Keep the existing constraints; only allow the new internally tagged
    # everyday rung to be offset without a tournament.
    remove_check_constraint :sorae_manager_expenses, name: "sm_expense_finance_limits"
    add_check_constraint :sorae_manager_expenses, "credit_amount BETWEEN 0 AND amount AND (credit_amount=0 OR (visit_id IS NOT NULL AND category IN ('award','rung','gift') AND (tournament_id IS NOT NULL OR (category='rung' AND reference IS NOT NULL AND reference LIKE 'sm043:rung:%')))) AND payment_method IN ('cash','transfer','other') AND category IN ('other','stock','fish','labor','utilities','award','rung','gift','event')", name: "sm_expense_finance_limits"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restore a verified backup to preserve everyday reward credits."
  end
end
