# frozen_string_literal: true
module ::SoraeManager
  class ManualDebt < ::ActiveRecord::Base
    self.table_name = "sorae_manager_manual_debts"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :customer, class_name: "SoraeManager::Customer"
    def balance
      amount - paid - waived
    end
  end
end
