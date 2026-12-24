# frozen_string_literal: true
module ::SoraeManager
  class FishSettlement < ::ActiveRecord::Base
    self.table_name = "sorae_manager_fish_settlements"
    belongs_to :fish_document, class_name: "SoraeManager::FishDocument"
  end
end
