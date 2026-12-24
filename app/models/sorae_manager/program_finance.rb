# frozen_string_literal: true
module ::SoraeManager
  class ProgramFinance < ::ActiveRecord::Base
    self.table_name = "sorae_manager_program_finances"
    belongs_to :profile, class_name: "SoraeManager::Profile"
  end
end
