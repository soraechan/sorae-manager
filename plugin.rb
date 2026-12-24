# frozen_string_literal: true

# name: sorae-manager
# about: SORAE Quản lý hồ câu – vận hành, dịch vụ, khách quen và thanh toán
# version: 0.4.0
# authors: Sorae.vn

enabled_site_setting :sorae_manager_enabled
register_asset "stylesheets/sorae-manager.scss"
register_svg_icon "store"

module ::SoraeManager
  PLUGIN_NAME = "sorae-manager"

  def self.allowed?(user)
    return false unless SiteSetting.sorae_manager_enabled && user && user.active? && !user.suspended? && !user.staged?
    return true if user.admin?
    group = ::Group.find_by(name: SiteSetting.sorae_manager_owner_group)
    group.present? && ::GroupUser.exists?(group_id: group.id, user_id: user.id)
  end

  def self.live_available?
    defined?(::SoraeTournaments::Pond) && ActiveRecord::Base.connection.data_source_exists?("sorae_fishing_ponds")
  end
end

require_relative "lib/sorae_manager/engine"

after_initialize do
  add_to_serializer(:current_user, :sorae_manager_allowed) do
    ::SoraeManager.allowed?(object)
  end
end
