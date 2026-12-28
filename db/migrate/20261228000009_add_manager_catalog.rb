# frozen_string_literal: true
class AddManagerCatalog < ActiveRecord::Migration[7.2]
  def change
    add_column :sorae_manager_fish_types, :catalog_active, :boolean, default: true, null: false
    add_column :sorae_manager_fish_types, :catalog_group, :string, limit: 20
    add_column :sorae_manager_catches, :fish_type_id, :bigint
    add_index :sorae_manager_catches, :fish_type_id
  end
end
