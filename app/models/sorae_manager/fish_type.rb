# frozen_string_literal: true
module ::SoraeManager
  class FishType < ::ActiveRecord::Base
    self.table_name = "sorae_manager_fish_types"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
