# frozen_string_literal: true
module ::SoraeManager
  class ArchivedProgram < ::ActiveRecord::Base
    self.table_name = "sorae_manager_archived_programs"
    def self.preserve!(t)
      profile = Profile.find_by(pond_id: t.pond_id)
      return unless profile
      row = find_or_initialize_by(profile_id: profile.id, tournament_id: t.id)
      row.update!(snapshot: t.slice(:id, :title, :status, :program_kind, :starts_at, :ends_at, :deleted_at))
    end
    FinanceEvent = Struct.new(:id, :snapshot) do
      def live?
        false
      end
      def slice(*keys)
        snapshot.slice(*keys.map(&:to_s))
      end
    end
    def finance_event
      FinanceEvent.new(tournament_id, snapshot)
    end
  end
end
