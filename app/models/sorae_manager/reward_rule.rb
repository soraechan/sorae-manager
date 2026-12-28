# frozen_string_literal: true
module ::SoraeManager
  class RewardRule < ::ActiveRecord::Base
    self.table_name = "sorae_manager_reward_rules"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
