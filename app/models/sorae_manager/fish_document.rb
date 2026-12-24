# frozen_string_literal: true
module ::SoraeManager
  class FishDocument < ::ActiveRecord::Base
    self.table_name = "sorae_manager_fish_documents"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :visit, class_name: "SoraeManager::Visit", optional: true
    has_many :settlements, class_name: "SoraeManager::FishSettlement"
    def balance
      total - cash_settled - offset_amount - invoice_amount
    end
  end
end
