# frozen_string_literal: true

module ::SoraeManager
  class Event < ::ActiveRecord::Base
    self.table_name = "sorae_manager_events"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
