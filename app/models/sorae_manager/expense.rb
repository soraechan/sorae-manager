# frozen_string_literal: true

module ::SoraeManager
  class Expense < ::ActiveRecord::Base
    self.table_name = "sorae_manager_expenses"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
