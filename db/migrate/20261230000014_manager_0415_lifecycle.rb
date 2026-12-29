# frozen_string_literal: true
class Manager0415Lifecycle < ActiveRecord::Migration[7.2]
  def up
    add_column :sorae_manager_profiles, :purge_at, :datetime
    add_column :sorae_manager_profiles, :archive_notice_at, :datetime
    add_index :sorae_manager_profiles, :purge_at
    add_column :sorae_fishing_ponds, :manager_hidden, :boolean, null: false, default: false
    create_table :sorae_manager_admin_audits do |t|
      t.bigint :pond_id, null: false
      t.bigint :actor_id, null: false
      t.string :operation, null: false
      t.jsonb :details, null: false, default: {}
      t.timestamps
    end
    add_index :sorae_manager_admin_audits, :pond_id
    # Existing archives receive a new grace period; never delete on upgrade.
    execute "UPDATE sorae_manager_profiles SET purge_at = CURRENT_TIMESTAMP + INTERVAL '15 days' WHERE archived_at IS NOT NULL"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restore a verified backup before downgrading lifecycle management."
  end
end
