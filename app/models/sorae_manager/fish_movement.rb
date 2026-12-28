# frozen_string_literal: true
module ::SoraeManager
  class FishMovement < ::ActiveRecord::Base
    self.table_name = "sorae_manager_fish_movements"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
