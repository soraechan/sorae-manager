# frozen_string_literal: true
module ::SoraeManager
  class AdminAudit < ::ActiveRecord::Base
    self.table_name = "sorae_manager_admin_audits"
  end
end
