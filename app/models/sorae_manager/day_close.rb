# frozen_string_literal: true
module ::SoraeManager
  class DayClose < ::ActiveRecord::Base
    self.table_name = "sorae_manager_day_closes"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
