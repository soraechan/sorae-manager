# frozen_string_literal: true

module ::SoraeManager
  class Profile < ::ActiveRecord::Base
    self.table_name = "sorae_manager_profiles"
    belongs_to :pond, class_name: "::SoraeTournaments::Pond"
    has_many :categories, class_name: "SoraeManager::Category"
    has_many :products, class_name: "SoraeManager::Product"
    has_many :plans, class_name: "SoraeManager::Plan"
    has_many :customers, class_name: "SoraeManager::Customer"
    has_many :bookings, class_name: "SoraeManager::Booking"
    has_many :visits, class_name: "SoraeManager::Visit"
    has_many :incomes, class_name: "SoraeManager::Income"
    has_many :program_finances, class_name: "SoraeManager::ProgramFinance"
    has_many :expenses, class_name: "SoraeManager::Expense"
    has_many :manual_debts, class_name: "SoraeManager::ManualDebt"
    has_many :day_closes, class_name: "SoraeManager::DayClose"
    has_many :fish_types, class_name: "SoraeManager::FishType"
    has_many :fish_documents, class_name: "SoraeManager::FishDocument"
    has_many :members, class_name: "SoraeManager::Member"
    has_many :fish_movements, class_name: "SoraeManager::FishMovement"
    has_many :reward_rules, class_name: "SoraeManager::RewardRule"
    has_many :ring_movements, class_name: "SoraeManager::RingMovement"
    has_many :reward_claims, class_name: "SoraeManager::RewardClaim"
    has_many :events, class_name: "SoraeManager::Event"
  end
end
