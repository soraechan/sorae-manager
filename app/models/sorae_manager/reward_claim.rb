# frozen_string_literal: true
module ::SoraeManager
  class RewardClaim < ::ActiveRecord::Base
    self.table_name = "sorae_manager_reward_claims"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    def balance
      amount - credit - paid
    end
  end
end
