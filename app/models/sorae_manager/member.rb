# frozen_string_literal: true
module ::SoraeManager
  class Member < ::ActiveRecord::Base
    self.table_name = "sorae_manager_members"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
