# frozen_string_literal: true

class LinkManagerRewardToLiveWeighing < ActiveRecord::Migration[7.2]
  def change
    add_column :sorae_manager_catches, :live_weighing_id, :bigint
    add_index :sorae_manager_catches, :live_weighing_id, unique: true,
      where: "live_weighing_id IS NOT NULL AND voided_at IS NULL", name: "idx_sm_catches_live_weighing_active"
  end
end
