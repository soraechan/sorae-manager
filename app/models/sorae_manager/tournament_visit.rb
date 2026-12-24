# frozen_string_literal: true
module ::SoraeManager
  class TournamentVisit < ::ActiveRecord::Base
    self.table_name = "sorae_manager_tournament_visits"
    belongs_to :visit, class_name: "SoraeManager::Visit"
  end
end
