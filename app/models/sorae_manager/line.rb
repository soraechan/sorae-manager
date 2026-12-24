# frozen_string_literal: true

module ::SoraeManager
  class Line < ::ActiveRecord::Base
    self.table_name = "sorae_manager_lines"
    belongs_to :visit, class_name: "SoraeManager::Visit"
  end
end
