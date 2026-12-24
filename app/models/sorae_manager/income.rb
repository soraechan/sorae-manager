# frozen_string_literal: true
module ::SoraeManager
  class Income < ::ActiveRecord::Base
    self.table_name = "sorae_manager_incomes"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
