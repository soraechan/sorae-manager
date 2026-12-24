# frozen_string_literal: true

module ::SoraeManager
  class Plan < ::ActiveRecord::Base
    self.table_name = "sorae_manager_plans"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
