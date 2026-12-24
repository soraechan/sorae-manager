# frozen_string_literal: true
module ::SoraeManager
  class Payment < ::ActiveRecord::Base
    self.table_name = "sorae_manager_payments"
    belongs_to :visit, class_name: "SoraeManager::Visit"
  end
end
