# frozen_string_literal: true
module ::SoraeManager
  class RingMovement < ::ActiveRecord::Base
    self.table_name = "sorae_manager_ring_movements"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
