# frozen_string_literal: true

module ::SoraeManager
  class Customer < ::ActiveRecord::Base
    self.table_name = "sorae_manager_customers"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
