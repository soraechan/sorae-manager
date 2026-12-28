# frozen_string_literal: true

require "csv"
require "securerandom"
require_relative "../../../lib/sorae_manager/operations"
require_relative "../../../lib/sorae_manager/presenter"
require_relative "../../../lib/sorae_manager/finance_report"
require_relative "../../../lib/sorae_manager/extension_presenter"

module ::SoraeManager
  class ManagerController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login
    before_action :privacy
    before_action :authorize!
    before_action :load_pond, only: [:show, :activate, :command, :report, :finance, :customer_history, :business, :delete_empty_pond, :billing, :billing_detail, :visit_history, :inventory]

    rescue_from RuleError do |e|
      render json: { errors: [e.message] }, status: e.is_a?(Conflict) ? :conflict : :unprocessable_entity
    end
    rescue_from ActiveRecord::RecordNotFound do
      render json: { errors: ["Không tìm thấy dữ liệu trong hồ của bạn."] }, status: :not_found
    end
    rescue_from ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique do
      render json: { errors: ["Dữ liệu không hợp lệ hoặc vừa được thay đổi. Hãy tải lại và kiểm tra."] }, status: :unprocessable_entity
    end

    def index
      return render("default/empty") unless request.format.json? || request.xhr?
      render json: { ponds: pond_rows, user_id: current_user.id }
    end

    def show
      p = Profile.find_by(pond_id: @pond.id)
      unless p
        raise Discourse::InvalidAccess unless owner_of_pond?
        return render json: { pond: Presenter.pond_row(@pond), profile: nil }
      end
      p.with_lock { authorize_pond!; render json: state_for(p) }
    end

    def create_pond
      raise Discourse::InvalidAccess unless ::SoraeManager.owner_allowed?(current_user)
      name = params[:name].is_a?(String) ? params[:name].strip : ""
      address = params[:address].is_a?(String) ? params[:address].strip : ""
      raise RuleError, "Nhập tên hồ (tối đa 140 ký tự) và địa chỉ (250 ký tự)." unless name.present? && name.length <= 140 && address.present? && address.length <= 250
      count = params[:seat_count]
      warning = params[:warning_minutes].presence || "30"
      if count.present?
        raise RuleError, "Số ô 1–500, nhắc trước 1–180 phút." unless /\A\d{1,3}\z/.match?(count.to_s) && count.to_i.between?(1,500) && /\A\d{1,3}\z/.match?(warning.to_s) && warning.to_i.between?(1,180)
      end
      pond = nil
      current_user.with_lock do
        authorize!
        raise Discourse::InvalidAccess unless ::SoraeManager.owner_allowed?(current_user)
        existing = own_ponds.where("lower(name) = lower(?)", name).first
        if existing
          raise RuleError, "Tên hồ đã tồn tại. Chọn hồ có sẵn hoặc nhập tên cơ sở khác." unless existing.address == address
          pond = existing
        else
          raise RuleError, "Đã đạt giới hạn 100 hồ." if own_ponds.count >= 100
          base = name.tr("đĐ","dD").parameterize.sub(/\Aho-cau-/, "")[0, 115].presence || "sorae"
          slug = "ho-cau-#{base}-#{SecureRandom.hex(6)}"
          pond = own_ponds.create!(name: name, address: address, slug: slug)
        end
        if count.present?
          pond.with_lock do
            Profile.find_or_create_by!(pond_id: pond.id) do |p|
              p.seat_count = count.to_i
              p.warning_minutes = warning.to_i
            end
          end
        end
      end
      render json: { ponds: pond_rows, pond_id: pond.id }, status: :created
    end

    def activate
      raise Discourse::InvalidAccess unless owner_of_pond?
      profile = nil
      @pond.with_lock do
        authorize_pond!
        profile = Profile.find_or_create_by!(pond_id: @pond.id)
        raise RuleError, "Hồ đã lưu trữ." if profile.archived_at.present?
      end
      profile.with_lock { authorize_pond!; render json: state_for(profile) }
    end

    def command
      p = Profile.find_by!(pond_id: @pond.id)
      operation = params[:operation].to_s
      key = params[:request_key].to_s
      raise RuleError, "Mã yêu cầu không hợp lệ." unless /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i.match?(key)
      raw = params[:payload]
      raise RuleError, "Dữ liệu không hợp lệ." unless raw.is_a?(String) && raw.bytesize <= 12_000
      begin
        payload = JSON.parse(raw)
      rescue JSON::ParserError
        raise RuleError, "Dữ liệu JSON không hợp lệ."
      end
      raise RuleError, "Dữ liệu không hợp lệ." unless payload.is_a?(Hash)
      revision = params[:revision].to_s
      raise RuleError, "Phiên bản dữ liệu không hợp lệ." unless /\A\d{1,15}\z/.match?(revision)
      fingerprint = Digest::SHA256.hexdigest([operation, raw, revision].join("\0"))
      # Serialize all changes for one pond, recheck group/ownership under lock.
      p.with_lock do
        authorize_pond!
        ModulePolicy.check_staff!(p,current_user,operation,payload)
        previous = p.events.find_by(request_key: key)
        if previous
          raise Conflict, "Mã yêu cầu đã được dùng cho thao tác khác." unless previous.fingerprint == fingerprint && previous.actor_id == current_user.id
        else
          raise Conflict, "Dữ liệu đã thay đổi trên thiết bị khác. Tải lại rồi kiểm tra." unless p.revision == revision.to_i
          result = Operations.new(p, current_user, payload).execute!(operation)
          p.events.create!(actor_id: current_user.id, request_key: key, operation: operation, fingerprint: fingerprint, details: result)
          p.update!(revision: p.revision + 1)
        end
        render json: state_for(p)
      end
    end

    def billing
      p = Profile.find_by!(pond_id: @pond.id)
      filter = params[:filter].presence || "all"
      query = params[:q].presence || ""
      raise RuleError, "Bộ lọc hóa đơn không hợp lệ." unless %w[all active due debt paid].include?(filter) && query.is_a?(String) && query.length <= 120
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        render json: Presenter.new(p).billing(filter, query, params[:page].to_i.clamp(1, 100_000))
      end
    end

    def billing_detail
      p = Profile.find_by!(pond_id: @pond.id)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        v = p.visits.where(status: %w[open released paid]).find(params[:visit_id])
        render json: Presenter.new(p).billing_detail(v, params[:page].to_i.clamp(1, 100_000))
      end
    end

    def visit_history
      p = Profile.find_by!(pond_id: @pond.id)
      filter = params[:filter].presence || "all"
      raise RuleError, "Bộ lọc lịch sử không hợp lệ." unless VisitHistory::FILTERS.include?(filter)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        v = p.visits.find(params[:visit_id])
        render json: VisitHistory.new(p, v).call(filter, params[:page].to_i.clamp(1, 100_000))
      end
    end

    def report
      p = Profile.find_by!(pond_id: @pond.id)
      date = params[:day].presence || Time.current.in_time_zone(Presenter::ZONE).to_date.iso8601
      raise RuleError, "Ngày báo cáo không hợp lệ." unless date.is_a?(String) && /\A\d{4}-\d{2}-\d{2}\z/.match?(date)
      begin
        day = Date.iso8601(date)
      rescue Date::Error
        raise RuleError, "Ngày báo cáo không hợp lệ."
      end
      raise RuleError, "Ngày báo cáo không hợp lệ." unless day.year.between?(2000, 2100)
      pages = %i[page expense_page audit_page].map { |key| params[key].to_i.clamp(1, 100_000) }
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        presenter = Presenter.new(p)
        if request.format.csv?
          rows = presenter.export_rows(day)
          csv = CSV.generate do |out|
            rows.each { |row| out << row.map { |value| safe_csv_cell(value) } }
          end
          send_data "\uFEFF" + csv, filename: "sorae-thu-chi-#{@pond.id}-#{day.iso8601}.csv", type: "text/csv; charset=utf-8"
        else
          render json: presenter.report(day, *pages)
        end
      end
    end

    def finance
      p = Profile.find_by!(pond_id: @pond.id)
      raw_id = params[:tournament_id].presence
      raise RuleError, "Mã chương trình không hợp lệ." if raw_id && !/\A\d{1,15}\z/.match?(raw_id.to_s)
      from = params[:from].presence
      to = params[:to].presence
      period = nil
      if from || to
        raise RuleError, "Nhập đủ ngày bắt đầu và kết thúc." unless from && to && /\A\d{4}-\d{2}-\d{2}\z/.match?(from.to_s) && /\A\d{4}-\d{2}-\d{2}\z/.match?(to.to_s)
        begin
          first, last = Date.iso8601(from), Date.iso8601(to)
          raise RuleError, "Khoảng ngày không hợp lệ (tối đa 366 ngày)." unless first.year.between?(2000,2100) && last.year.between?(2000,2100) && (last-first).between?(0,365)
          zone = Time.find_zone!(Presenter::ZONE)
          period = first.in_time_zone(zone)...(last+1).in_time_zone(zone)
        rescue Date::Error, ArgumentError
          raise RuleError, "Ngày không hợp lệ."
        end
      end
      # Entire lifetime is supported for a selected event; whole-pond default is today.
      period ||= Presenter.new(p).range(Presenter.new(p).today) unless raw_id
      pages = %i[page ledger_page].map { |k| params[k].to_i.clamp(1,100_000) }
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        report = FinanceReport.new(p, tournament_id: raw_id, period: period)
        if request.format.csv?
          csv = CSV.generate { |out| report.export.each { |r| out << r.map { |v| safe_csv_cell(v) } } }
          send_data "\uFEFF" + csv, filename: "sorae-doi-soat-#{@pond.id}-#{raw_id || 'all'}.csv", type: "text/csv; charset=utf-8"
        else
          render json: report.data(*pages)
        end
      end
    end

    def inventory
      p = Profile.find_by!(pond_id: @pond.id)
      begin
        first = Date.iso8601(params[:from].to_s)
        last = Date.iso8601(params[:to].to_s)
        raise RuleError, "Khoảng ngày không hợp lệ (tối đa 366 ngày)." unless first.year.between?(2000,2100) && last.year.between?(2000,2100) && (last-first).between?(0,365)
      rescue ArgumentError, TypeError
        raise RuleError, "Ngày không hợp lệ."
      end
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        fish = params[:fish_type_id].presence
        p.fish_types.find(fish) if fish
        render json: ExtensionPresenter.new(p).history(first,last,fish,params[:page].to_i.clamp(1,100_000))
      end
    end

    def business
      p = Profile.find_by!(pond_id: @pond.id)
      first_raw = params[:from].presence || Presenter.new(p).today.iso8601
      last_raw = params[:to].presence || first_raw
      begin
        first,last = Date.iso8601(first_raw),Date.iso8601(last_raw)
        raise RuleError, "Khoảng ngày không hợp lệ (tối đa 366 ngày)." unless first.year.between?(2000,2100) && last.year.between?(2000,2100) && (last-first).between?(0,365)
      rescue ArgumentError, TypeError
        raise RuleError, "Ngày không hợp lệ."
      end
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        render json: BusinessReport.new(p).data(first,last,page: params[:page].to_i.clamp(1,100_000),actor: params[:actor].presence,operation: params[:operation].presence,detail: true)
      end
    end

    def delete_empty_pond
      raise Discourse::InvalidAccess unless owner_of_pond?
      raise RuleError, "Xác nhận xóa hồ trống." unless params[:confirm].to_s == "true"
      p = Profile.find_by(pond_id: @pond.id)
      operation = lambda do
        @pond.with_lock do
          authorize_pond!
          raise Discourse::InvalidAccess unless owner_of_pond?
          raise RuleError, "Hồ có lịch sử giải; dùng lưu trữ." if @pond.tournaments.exists?
          raise RuleError, "Hồ vừa được kích hoạt; tải lại trước khi xóa." if !p && Profile.exists?(pond_id: @pond.id)
          if p
            scopes = [p.visits,p.bookings,p.customers,p.categories,p.products,p.plans,p.events,p.program_finances,p.expenses,p.incomes,p.fish_types,p.fish_documents,p.manual_debts,p.day_closes,p.members,p.fish_movements,p.reward_rules,p.reward_claims]
            raise RuleError, "Hồ có dữ liệu; dùng lưu trữ để bảo toàn lịch sử." if scopes.any?(&:exists?)
            p.destroy!
          end
          @pond.destroy!
        end
      end
      p ? p.with_lock(&operation) : operation.call
      render json: { ponds: pond_rows }
    end

    def customer_history
      p = Profile.find_by!(pond_id: @pond.id)
      page = params[:page].to_i.clamp(1, 100_000)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        customer = p.customers.find(params[:customer_id])
        render json: Presenter.new(p).customer_history(customer, page)
      end
    end

    private

    def safe_csv_cell(value)
      return value unless value.is_a?(String)
      # Spreadsheet formula injection protection; retain legitimate text.
      value.match?(/\A[[:space:]]*[=+@-]/) || value.match?(/\A[\t\r\n]/) ? "'#{value}" : value
    end

    def privacy
      response.headers["Cache-Control"] = "private, no-store"
      response.headers["Referrer-Policy"] = "no-referrer"
    end

    def authorize!
      raise Discourse::InvalidAccess unless ::SoraeManager.allowed?(current_user)
      raise RuleError, "Cần cài SORAE TRỰC TIẾP v0.1.26 (hoặc bản tương thích) trước." unless ::SoraeManager.live_available?
    end

    def own_ponds
      ::SoraeTournaments::Pond.where(owner_id: current_user.id)
    end

    def owned_ponds
      return ::SoraeTournaments::Pond.none unless ::SoraeManager.owner_allowed?(current_user)
      current_user.admin? ? ::SoraeTournaments::Pond.all : own_ponds
    end

    def accessible_ponds
      shared = Profile.where(id: Member.where(user_id: current_user.id).select(:profile_id)).select(:pond_id)
      owned_ponds.or(::SoraeTournaments::Pond.where(id: shared))
    end

    def owner_of_pond?
      owned_ponds.exists?(id: @pond.id)
    end

    def state_for(p)
      return ExtensionPresenter.new(p).limited(current_user) unless ModulePolicy.full_read?(p,current_user)
      Presenter.new(p).state.merge(extension: ExtensionPresenter.new(p).data(current_user))
    end

    def pond_rows
      ponds = accessible_ponds.order(:name, :id).to_a
      configured = Profile.where(pond_id: ponds.map(&:id)).index_by(&:pond_id)
      ponds.map { |pond| Presenter.pond_row(pond, configured[pond.id]&.id).merge(archived_at: configured[pond.id]&.archived_at) }
    end

    def load_pond
      @pond = accessible_ponds.find(params[:id])
    end

    def authorize_pond!
      authorize!
      raise Discourse::InvalidAccess unless accessible_ponds.exists?(id: @pond.id)
    end
  end
end
