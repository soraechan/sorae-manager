# frozen_string_literal: true

module ::SoraeManager
  class Product < ::ActiveRecord::Base
    self.table_name = "sorae_manager_products"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :category, class_name: "SoraeManager::Category"
  end
end
