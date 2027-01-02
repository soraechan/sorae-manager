# frozen_string_literal: true

require "csv"
require "securerandom"
require "base64"
require_relative "../../../lib/sorae_manager/operations"
require_relative "../../../lib/sorae_manager/presenter"
require_relative "../../../lib/sorae_manager/finance_report"
require_relative "../../../lib/sorae_manager/extension_presenter"
require_relative "../../../lib/sorae_manager/pond_lifecycle"

module ::SoraeManager
  class ManagerController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login
    before_action :privacy
    before_action :authorize!
    before_action :load_pond, only: [:show, :activate, :command, :report, :finance, :customer_history, :business, :delete_empty_pond, :billing, :billing_detail, :visit_history, :inventory, :seat_history, :private_image, :fish_history, :reward_options, :catch_log]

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
      render json: { ponds: pond_rows, user_id: current_user.id, default_pond_id: user_default_pond, is_admin: current_user.admin? }
    end

    def show
      p = Profile.find_by(pond_id: @pond.id)
      unless p
        raise Discourse::InvalidAccess unless owner_of_pond?
        return render json: { pond: pond_row(@pond, nil), profile: nil }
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

    def lifecycle
      PondLifecycle.perform!(params[:id], current_user, params[:operation].to_s, confirmation: params[:confirmation])
      render json: { ponds: pond_rows, default_pond_id: user_default_pond }
    end

    def command
      p = Profile.find_by!(pond_id: @pond.id)
      operation = params[:operation].to_s
      key = params[:request_key].to_s
      raise RuleError, "Mã yêu cầu không hợp lệ." unless /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i.match?(key)
      raw = params[:payload]
      raise RuleError, "Dữ liệu không hợp lệ." unless raw.is_a?(String) && raw.bytesize <= 700_000
      begin
        payload = JSON.parse(raw)
      rescue JSON::ParserError
        raise RuleError, "Dữ liệu JSON không hợp lệ."
      end
      raise RuleError, "Dữ liệu không hợp lệ." unless payload.is_a?(Hash)
      images = payload.delete("private_images") || []
      raise RuleError, "Ảnh đính kèm không hợp lệ." unless images.is_a?(Array) && images.length <= 3
      raise RuleError, "Thao tác không hỗ trợ ảnh." if images.any? && !%w[receive pay checkout batch_pay release release_unpaid batch_release book_calendar cancel_booking add_service add_services extend void_line add_income add_expense void_income void_expense customer_debt_pay customer_debt_adjust fish_document fish_settlement inventory_stock grant_visit_reward claim_reward settle_reward quick_reward close_day save_customer edit_catch record_catch managed_catch save_reward_rule].include?(operation)
      raise RuleError, "Chỉ một ảnh đại diện." if %w[save_customer save_reward_rule].include?(operation) && images.length>1
      raise RuleError, "Dữ liệu quá lớn." if payload.to_json.bytesize > (operation == "receive_seats_batch" ? 300_000 : 12_000)
      revision = params[:revision].to_s
      raise RuleError, "Phiên bản dữ liệu không hợp lệ." unless /\A\d{1,15}\z/.match?(revision)
      fingerprint = Digest::SHA256.hexdigest([operation, raw, revision].join("\0"))
      # Serialize all changes for one pond, recheck group/ownership under lock.
      p.with_lock do
        authorize_pond!
        ModulePolicy.check_staff!(p,current_user,operation,payload)
        raise Discourse::InvalidAccess if images.any? && !ModulePolicy.full_read?(p,current_user)
        previous = p.events.find_by(request_key: key)
        if previous
          raise Conflict, "Mã yêu cầu đã được dùng cho thao tác khác." unless previous.fingerprint == fingerprint && previous.actor_id == current_user.id
        else
          raise Conflict, "Dữ liệu đã thay đổi trên thiết bị khác. Tải lại rồi kiểm tra." unless p.revision == revision.to_i
          # Snapshot only for commands carrying evidence, under the same pond lock.
          ledger_scopes = images.any? ? [Payment.where(visit_id:p.visits.select(:id)),p.incomes,p.expenses] : []
          ledger_max = ledger_scopes.map { |scope| scope.maximum(:id).to_i }
          result = Operations.new(p, current_user, payload).execute!(operation)
          if images.any?
            ids = images.map do |encoded|
              raise RuleError, "Ảnh JPEG không hợp lệ." unless encoded.is_a?(String) && encoded.bytesize <= 220_000
              begin
                bytes = Base64.strict_decode64(encoded)
              rescue ArgumentError
                raise RuleError, "Ảnh không hợp lệ."
              end
              raise RuleError, "Ảnh JPEG quá lớn hoặc không hợp lệ." unless bytes.bytesize.between?(4,165_000) && bytes.start_with?("\xFF\xD8\xFF".b) && bytes.end_with?("\xFF\xD9".b)
              PrivateImage.create!(profile_id:p.id,actor_id:current_user.id,content:bytes).id
            end
            result[:image_ids] = ids
            ledger_scopes.zip(ledger_max).each do |scope, max_id|
              scope.where("id > ?",max_id).update_all(image_ids:ids)
            end
            p.customers.find(result[:customer_id]).update!(avatar_id:ids.first) if operation=="save_customer"
            p.reward_rules.where(kind:"ring").find(result[:reward_rule_id]).update!(sample_image_id:ids.first) if operation=="save_reward_rule"
          end
          p.events.create!(actor_id: current_user.id, request_key: key, operation: operation, fingerprint: fingerprint, details: result)
          p.update!(revision: p.revision + 1)
        end
        render json: state_for(p)
      end
    end

    def set_default_pond
      id = params[:pond_id].presence
      accessible_ponds.where(manager_hidden: false).find(id) if id
      raise RuleError, "Hồ đã lưu trữ." if id && Profile.where(pond_id:id).where.not(archived_at:nil).exists?
      current_user.custom_fields["sorae_manager_default_pond"] = id.to_s
      current_user.save_custom_fields
      render json: {default_pond_id:user_default_pond}
    end

    def reward_options
      p = Profile.find_by!(pond_id:@pond.id)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        payload = params.permit(:visit_id,:kind,:fish_type_id,:catch_id,:live_weighing_id,:occurred_at).to_h
        # Preview does not authorize a write; quick_reward revalidates under lock.
        render json: {rules: Operations.new(p,current_user,payload).reward_options}
      end
    end

    def private_image
      p = Profile.find_by!(pond_id:@pond.id)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        r = PrivateImage.where(profile_id:p.id).find(params[:image_id])
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Content-Security-Policy"] = "default-src 'none'; sandbox"
        send_data r.content, type:"image/jpeg", disposition:"inline"
      end
    end

    def seat_history
      p = Profile.find_by!(pond_id:@pond.id)
      n = params[:seat].to_i
      raise RuleError, "Ô không hợp lệ." unless n.between?(1,p.seat_count)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        moved = p.events.where(operation:"move").where("details @> ?::jsonb OR details @> ?::jsonb", {from:n}.to_json,{to:n}.to_json)
          .select(Arel.sql("(details->>'visit_id')::bigint"))
        scope = p.visits.where(seat:n).or(p.visits.where(initial_seat:n)).or(p.visits.where(id:moved))
        begin
          first=Date.iso8601(params[:from]) if params[:from].present?
          last=Date.iso8601(params[:to]) if params[:to].present?
          raise ArgumentError if first && last && first>last
          scope=scope.where("started_at >= ?",Presenter.new(p).range(first).begin) if first
          scope=scope.where("started_at < ?",Presenter.new(p).range(last).end) if last
        rescue ArgumentError,TypeError
          raise RuleError, "Khoảng ngày không hợp lệ."
        end
        page = params[:page].to_i.clamp(1,100_000)
        presenter = Presenter.new(p)
        render json: {visits:scope.order(started_at: :desc,id: :desc).offset((page-1)*20).limit(20).map { |v|
          row = presenter.visit_row(v,line_rows:false)
          row.merge(session_ca: presenter.session_ca(v,n,row[:tournament_id]))
        },total:scope.count,page:page}
      end
    end

    def billing
      p = Profile.find_by!(pond_id: @pond.id)
      filter = params[:filter].presence || "all"
      query = params[:q].presence || ""
      period = params[:period].presence || "all"
      raise RuleError, "Khoảng hóa đơn không hợp lệ." unless %w[all recent].include?(period)
      raise RuleError, "Bộ lọc hóa đơn không hợp lệ." unless %w[all active due debt paid].include?(filter) && query.is_a?(String) && query.length <= 120
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        render json: Presenter.new(p).billing(filter, query, params[:page].to_i.clamp(1, 100_000), period: period)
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
        actor = params[:actor].presence
        raise RuleError, "Người giao dịch không hợp lệ." if actor && actor!="unknown" && !/\A\d{1,15}\z/.match?(actor.to_s)
        report = FinanceReport.new(p, tournament_id: raw_id, period: period,actor:actor)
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

    def catch_log
      p = Profile.find_by!(pond_id: @pond.id)
      begin
        day = Date.iso8601(params[:day].presence || Presenter.new(p).today.iso8601)
        raise ArgumentError unless day.year.between?(2000,2100)
      rescue ArgumentError,TypeError
        raise RuleError, "Ngày không hợp lệ."
      end
      seat = params[:seat].presence
      species = params[:species].to_s.strip.presence
      weighed = params[:weighed].presence
      raise RuleError,"Bộ lọc không hợp lệ." if (seat && (!/\A[1-9][0-9]{0,2}\z/.match?(seat.to_s) || seat.to_i>500)) || (species && species.length>80) || ![nil,"yes","no"].include?(weighed)
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        render json: ExtensionPresenter.new(p).daily_log(day,species:species,seat:seat,weighed:weighed,page:params[:page].to_i.clamp(1,100_000))
      end
    end

    def fish_history
      p=Profile.find_by!(pond_id:@pond.id)
      begin
        first=Date.iso8601(params[:from].presence || Presenter.new(p).today.iso8601)
        last=Date.iso8601(params[:to].presence || first.iso8601)
        raise ArgumentError unless (last-first).between?(0,365)
      rescue ArgumentError,TypeError
        raise RuleError, "Khoảng ngày không hợp lệ (tối đa 366 ngày)."
      end
      kind=params[:kind].to_s
      status=params[:status].to_s
      q=params[:q].to_s.strip
      raise RuleError,"Bộ lọc không hợp lệ." unless ["","buy","sell","stock"].include?(kind) && ["","due","paid"].include?(status) && q.length<=120
      p.with_lock do
        authorize_pond!
        raise Discourse::InvalidAccess unless ModulePolicy.full_read?(p,current_user)
        scope=p.fish_documents.where("COALESCE(occurred_at,created_at)>=? AND COALESCE(occurred_at,created_at)<?",Presenter.new(p).range(first).begin,Presenter.new(p).range(last).end)
        scope=scope.where(kind:kind) if kind.present?
        scope=scope.where("total-cash_settled-offset_amount-invoice_amount #{status=="due" ? ">" : "="} 0") if status.present?
        if q.present?
          like="%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
          scope=scope.where("party ILIKE ? OR items::text ILIKE ? OR id::text ILIKE ?",like,like,like)
        end
        page=params[:page].to_i.clamp(1,100_000)
        render json:{page:page,total:scope.count,documents:scope.order(Arel.sql("COALESCE(occurred_at,created_at) DESC"),id: :desc).offset((page-1)*50).limit(50).map { |r| BusinessReport.fish_row(r,settlements:true) }}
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
        size=params[:audit_size].to_i
        size=50 unless [20,50,100].include?(size)
        q=params[:q].to_s.strip
        raise RuleError, "Bộ lọc không hợp lệ." if q.length>120 || (params[:actor].present? && !/\A\d{1,15}\z/.match?(params[:actor].to_s))
        render json: BusinessReport.new(p).data(first,last,page: params[:page].to_i.clamp(1,100_000),actor: params[:actor].presence,operation: params[:operation].presence,detail: true,query:q,category:params[:category].presence,audit_size:size,audit_page:params[:audit_page].presence&.to_i&.clamp(1,100_000))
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
            scopes = [p.visits,p.bookings,p.customers,p.categories,p.products,p.plans,p.events,p.program_finances,p.expenses,p.incomes,p.fish_types,p.fish_documents,p.manual_debts,p.day_closes,p.members,p.fish_movements,p.reward_rules,p.reward_claims,p.ring_movements,PrivateImage.where(profile_id:p.id)]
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

    def user_default_pond
      id = current_user.custom_fields["sorae_manager_default_pond"].presence
      id && accessible_ponds.where(manager_hidden: false).exists?(id:id) && !Profile.where(pond_id:id).where.not(archived_at:nil).exists? ? id.to_s : nil
    end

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
      state = if ModulePolicy.full_read?(p,current_user)
        Presenter.new(p).state.merge(extension: ExtensionPresenter.new(p).data(current_user))
      else
        ExtensionPresenter.new(p).limited(current_user)
      end
      state.merge(pond: pond_row(p.pond, p))
    end

    def pond_rows
      ponds = accessible_ponds.order(:name, :id).to_a
      configured = Profile.where(pond_id: ponds.map(&:id)).index_by(&:pond_id)
      ponds.map { |pond| pond_row(pond, configured[pond.id]) }
    end

    def pond_row(pond, profile)
      Presenter.pond_row(pond, profile&.id).merge(archived_at: profile&.archived_at, purge_at: profile&.purge_at,
        hidden_from_picker: pond.manager_hidden, can_manage: current_user.admin? || pond.owner_id == current_user.id,
        owner_username: (pond.owner&.username if current_user.admin?))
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
