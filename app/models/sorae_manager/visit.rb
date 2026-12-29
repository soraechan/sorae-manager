# frozen_string_literal: true

module ::SoraeManager
  class Visit < ::ActiveRecord::Base
    self.table_name = "sorae_manager_visits"
    belongs_to :profile, class_name: "SoraeManager::Profile"
    belongs_to :customer, class_name: "SoraeManager::Customer", optional: true
    has_many :lines, class_name: "SoraeManager::Line"
    has_many :catches, class_name: "SoraeManager::Catch"

    has_many :payments, class_name: "SoraeManager::Payment"
    has_many :tournament_links, class_name: "SoraeManager::TournamentVisit"

    def balance
      calculate_total - discount - paid_amount - award_credit - deposit_credit - fish_credit - debt_waiver
    end

    def active_lines
      lines.where(voided_at: nil)
    end

    def calculate_total
      active_lines.sum("unit_price * quantity").to_i
    end
  end
end
