# frozen_string_literal: true

module ::SoraeManager
  class Catch < ::ActiveRecord::Base
    self.table_name = "sorae_manager_catches"
    belongs_to :visit, class_name: "SoraeManager::Visit"
  end
end
