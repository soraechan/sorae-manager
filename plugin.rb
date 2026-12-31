# frozen_string_literal: true

# name: sorae-manager
# about: SORAE Quản lý hồ câu – vận hành, dịch vụ, khách quen và thanh toán
# version: 0.4.27.1
# authors: Sorae.vn

enabled_site_setting :sorae_manager_enabled
register_asset "stylesheets/sorae-manager.scss"
register_svg_icon "store"

module ::SoraeManager
  PLUGIN_NAME = "sorae-manager"

  def self.owner_allowed?(user)
    return false unless SiteSetting.sorae_manager_enabled && user && user.active? && !user.suspended? && !user.staged?
    return true if user.admin?
    configured = SiteSetting.sorae_manager_allowed_groups.to_s.split(/[;,|]/).map(&:strip).reject(&:blank?)
    legacy = SiteSetting.sorae_manager_owner_group.to_s.split(/[;,|]/).map(&:strip).reject(&:blank?)
    group_ids = if configured.any?
      ::Group.where(id: configured.select { |v| /\A\d+\z/.match?(v) }.map(&:to_i)).or(::Group.where(name: configured)).pluck(:id)
    else
      ::Group.where(name: legacy).pluck(:id)
    end
    group_ids.any? && ::GroupUser.exists?(group_id: group_ids, user_id: user.id)
  end

  def self.allowed?(user)
    return true if owner_allowed?(user)
    return false unless SiteSetting.sorae_manager_enabled && user && user.active? && !user.suspended? && !user.staged?
    ActiveRecord::Base.connection.data_source_exists?("sorae_manager_members") &&
      ::SoraeManager::Member.exists?(user_id: user.id)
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
