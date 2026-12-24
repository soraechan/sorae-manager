# frozen_string_literal: true
class AddSoraeVisitPhone < ActiveRecord::Migration[7.2]
  def change
    add_column :sorae_manager_visits, :guest_phone, :string, limit: 40
  end
end
