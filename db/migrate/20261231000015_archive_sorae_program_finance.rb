# frozen_string_literal: true
class ArchiveSoraeProgramFinance < ActiveRecord::Migration[7.2]
  def change
    create_table :sorae_manager_archived_programs do |t|
      t.bigint :profile_id, null: false
      t.bigint :tournament_id, null: false
      t.jsonb :snapshot, null: false, default: {}
      t.timestamps
    end
    add_index :sorae_manager_archived_programs, [:profile_id, :tournament_id], unique: true, name: "idx_sm_archived_program"
  end
end
