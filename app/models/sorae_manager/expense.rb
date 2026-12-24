# frozen_string_literal: true

module ::SoraeManager
  class Expense < ::ActiveRecord::Base
    self.table_name = "sorae_manager_expenses"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :visit, class_name: "SoraeManager::Visit", optional: true

    def cash_amount
      amount - credit_amount
    end
  end
end
