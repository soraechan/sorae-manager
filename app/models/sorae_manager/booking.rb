# frozen_string_literal: true

module ::SoraeManager
  class Booking < ::ActiveRecord::Base
    self.table_name = "sorae_manager_bookings"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :customer, class_name: "SoraeManager::Customer", optional: true
  end
end
