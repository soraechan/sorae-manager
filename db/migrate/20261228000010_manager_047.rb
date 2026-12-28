# frozen_string_literal: true
class Manager047 < ActiveRecord::Migration[7.2]
  def change
    add_column :sorae_manager_catches, :occurred_at, :datetime
    add_column :sorae_manager_catches, :reported_seat, :integer
    add_column :sorae_manager_catches, :reported_guest, :string, limit: 120
    add_column :sorae_manager_customers, :avatar_id, :bigint
    add_index :sorae_manager_catches, :occurred_at
    create_table :sorae_manager_private_images do |t|
      t.references :profile, null: false, foreign_key: { to_table: :sorae_manager_profiles }
      t.bigint :actor_id, null: false
      t.binary :content, null: false
      t.timestamps
    end
  end
end
