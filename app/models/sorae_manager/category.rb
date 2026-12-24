# frozen_string_literal: true

module ::SoraeManager
  class Category < ::ActiveRecord::Base
    self.table_name = "sorae_manager_categories"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
