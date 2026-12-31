# frozen_string_literal: true
require "date"

module ::SoraeManager
  # Read-only financial view. A program is a subset of the pond ledger, not
  # a second ledger: linked visit IDs and explicit income/expense IDs are reused.
  class FinanceReport
    LIMIT = 100
    def initialize(profile, tournament_id: nil, period: nil, actor: nil)
      @p = profile
      if tournament_id
        @t = TournamentBridge.event_scope(profile).find_by(id: tournament_id) ||
          ArchivedProgram.find_by!(profile_id: profile.id, tournament_id: tournament_id).finance_event
      end
      @period = period
      @actor = actor
    end

    def visits
      scope = @p.visits.where.not(status: "cancelled")
      return scope unless @t
      scope.where(id: TournamentVisit.where(tournament_id: @t.id).select(:visit_id))
    end

    def payments
      filtered(Payment.where(visit_id: visits.select(:id)), :paid_at)
    end

    def incomes
      scope = @p.incomes
      scope = scope.where(tournament_id: @t.id) if @t
      filtered(scope, :received_at)
    end

    def expenses
      scope = @p.expenses
      scope = scope.where(tournament_id: @t.id) if @t
      filtered(scope, :spent_at)
    end

    def filtered(scope, column)
      @period ? scope.where(column => @period) : scope
    end

    def settings
      r = @t && @p.program_finances.find_by(tournament_id: @t.id)
      r ? r.slice(:fee_mode,:surcharge,:budget) : { fee_mode: "base", surcharge: 0, budget: 0 }
    end

    def totals
      # Invoice charges and receivables are a whole-program snapshot, independent
      # of the selected cash-flow period. No date-limited payment subquery is used
      # when computing current balances.
      v = visits
      line_total = Line.where(visit_id: v.select(:id), voided_at: nil).group(:kind).sum("unit_price * quantity")
      billed = line_total.values.sum
      discount = v.sum(:discount)
      amount_paid_all = v.sum(:paid_amount)
      credits_all = v.sum(:award_credit)
      other_credits = v.sum(:deposit_credit) + v.sum(:fish_credit) + v.sum(:debt_waiver)
      paid = payments.sum(:amount)
      income = incomes.where(voided_at: nil)
      expense = expenses.where(voided_at: nil)
      other_income = income.sum(:amount)
      expense_value = expense.sum(:amount)
      credits = expense.sum(:credit_amount)
      cash_expense = expense_value - credits
      award_value = expense.where(category: %w[award rung gift]).sum(:amount)
      period_lines = filtered(Line.where(visit_id:v.select(:id),voided_at:nil),:created_at)
      breakdown = %w[cash transfer other].map do |method|
        received = payments.where(payment_method:method).sum(:amount) + income.where(payment_method:method).sum(:amount)
        spent = expense.where(payment_method:method).sum(Arel.sql("amount-credit_amount"))
        {method:method,received:received,spent:spent,net:received-spent}
      end
      docs = @p.fish_documents
      claims = @p.reward_claims.where(voided_at:nil)
      if @t
        docs = docs.where(tournament_id:@t.id)
        claims = claims.where(visit_id:v.select(:id))
      end
      { methods:breakdown, period_billed:period_lines.sum("unit_price * quantity"),
        active_due:v.where(status:"open").sum(Arel.sql("COALESCE((SELECT SUM(unit_price * quantity) FROM sorae_manager_lines WHERE visit_id=sorae_manager_visits.id AND voided_at IS NULL),0)-discount-paid_amount-award_credit-deposit_credit-fish_credit-debt_waiver")),
        closed_due:v.where(status:"released").sum(Arel.sql(BusinessReport.balance_sql)),
        manual_due:@t ? nil : @p.manual_debts.sum(Arel.sql("amount-paid-waived")),
        fish_receivable:docs.where(kind:"sell").sum(Arel.sql("total-cash_settled-offset_amount-invoice_amount")),
        fish_payable:docs.where(kind:%w[buy stock]).sum(Arel.sql("total-cash_settled-offset_amount-invoice_amount")),
        reward_payable:claims.sum(Arel.sql("amount-paid-credit")),
        deposits_held:@t ? @p.bookings.where(status:"reserved",tournament_id:@t.id).sum(:deposit_amount) : @p.bookings.where(status:"reserved").sum(:deposit_amount),
        unlinked_fish: (@t && @t.live? && TournamentBridge.supported? ? @t.weighings.valid_records.where(manager_visit_id: nil).count : 0),
        visits: v.count, occupied: v.where(status: "open").count,
        fishing: line_total.fetch("fishing",0), event_fee: line_total.fetch("event_fee",0), service: line_total.fetch("service",0), fish_sale: line_total.fetch("fish_sale",0), other_credits: other_credits,
        billed: billed, discount: discount, billed_net: billed - discount,
        collected_all: amount_paid_all, credits_all: credits_all, receivable: billed - discount - amount_paid_all - credits_all - other_credits,
        payment_received: paid, other_income: other_income, received: paid + other_income,
        expense_value: expense_value, award_value: award_value, credit_offset: credits,
        cash_expense: cash_expense, cash_net: paid + other_income - cash_expense,
        payment_count: payments.count, income_count: incomes.count, expense_count: expenses.count,
        expense_categories: expense.group(:category).sum(:amount),
        cash_received: payments.where(payment_method: "cash").sum(:amount) + income.where(payment_method: "cash").sum(:amount),
        transfer_received: payments.where(payment_method: "transfer").sum(:amount) + income.where(payment_method: "transfer").sum(:amount),
        other_received: payments.where(payment_method: "other").sum(:amount) + income.where(payment_method: "other").sum(:amount),
      }
    end

    def actor_scope(scope)
      return scope unless @actor.present?
      scope.where(actor_id: @actor=="unknown" ? nil : @actor)
    end

    def self.actor_rows(rows)
      names = User.where(id: rows.map(&:actor_id).compact.uniq).pluck(:id,:username).to_h
      rows.map { |r| yield(r).merge(actor_id:r.actor_id,actor:names[r.actor_id],image_ids:r.respond_to?(:image_ids) ? r.image_ids : []) }
    end

    def staff_totals
      p = payments.group(:actor_id).sum(:amount)
      i = incomes.where(voided_at:nil).group(:actor_id).sum(:amount)
      e = expenses.where(voided_at:nil).group(:actor_id).sum(Arel.sql("amount-credit_amount"))
      ids = (p.keys+i.keys+e.keys).uniq
      names = User.where(id:ids.compact).pluck(:id,:username).to_h
      ids.map { |id| a=p.fetch(id,0)+i.fetch(id,0); b=e.fetch(id,0); {actor_id:id,actor:names[id],received:a,spent:b,net:a-b} }.sort_by { |r| [-r[:received],r[:actor_id].to_i] }
    end

    def data(page, ledger_page)
      presenter = Presenter.new(@p)
      payment_rows = actor_scope(payments).order(paid_at: :desc, id: :desc).offset((ledger_page-1)*LIMIT).limit(LIMIT)
      income_rows = actor_scope(incomes).order(received_at: :desc, id: :desc).offset((ledger_page-1)*LIMIT).limit(LIMIT)
      expense_rows = actor_scope(expenses).order(spent_at: :desc, id: :desc).offset((ledger_page-1)*LIMIT).limit(LIMIT)
      {
        tournament: @t && @t.slice(:id,:title,:status,:program_kind,:starts_at,:ends_at,:deleted_at),
        settings: settings, summary: totals, staff_totals:staff_totals, ledger_total:[actor_scope(payments).count,actor_scope(incomes).count,actor_scope(expenses).count].max, page: page, ledger_page: ledger_page,
        period: @period && [@period.begin.iso8601,@period.end.iso8601],
        visits: visits.order(started_at: :desc,id: :desc).offset((page-1)*50).limit(50).includes(:lines,:catches).map { |v| row = presenter.visit_row(v, line_rows: false); row.merge(session_ca: presenter.session_ca(v,v.seat,row[:tournament_id])) },
        payments: self.class.actor_rows(payment_rows.to_a) { |r| r.slice(:id,:visit_id,:amount,:payment_method,:paid_at,:note) },
        incomes: self.class.actor_rows(income_rows.to_a) { |r| r.slice(:id,:tournament_id,:name,:category,:amount,:payment_method,:reference,:received_at,:note,:voided_at) },
        expenses: self.class.actor_rows(expense_rows.to_a) { |r| r.slice(:id,:tournament_id,:name,:category,:amount,:payment_method,:reference,:visit_id,:credit_amount,:spent_at,:note,:voided_at).merge(cash_amount: r.cash_amount) },
      }
    end

    def export
      sum = totals
      raise RuleError, "Quá 10.000 bản ghi; chọn khoảng ngày nhỏ hơn." if payments.count + incomes.count + expenses.count > 10_000
      rows = [["Chương trình", @t&.title || "Toàn hồ"], ["Kỳ dòng tiền", @period ? "#{@period.begin.iso8601} – #{@period.end.iso8601} (không gồm cuối kỳ)" : "Toàn thời gian"],
        ["Giá trị hóa đơn toàn kỳ hiện tại",sum[:billed]],["Giảm giá",sum[:discount]],["Tiền đã thu từ lượt trong kỳ",sum[:payment_received]],
        ["Thu khác trong kỳ",sum[:other_income]],["Thực thu trong kỳ",sum[:received]],
        ["Tổng chi đã ghi trong kỳ",sum[:expense_value]],["Cấn trừ giải thưởng trong kỳ (không phải thu/chi tiền)",sum[:credit_offset]],
        ["Thực chi trong kỳ",sum[:cash_expense]],["Dòng tiền thu trừ chi trong kỳ",sum[:cash_net]],["Còn phải thu hiện tại",sum[:receivable]],["Hóa đơn phát sinh trong kỳ",sum[:period_billed]],*sum[:methods].map { |m| ["Phương thức #{m[:method]}",m[:received],m[:spent],m[:net]] },[],
        ["Bộ lọc nhật ký",@actor || "Tất cả người giao dịch"],["Loại", "ID", "Mã lượt", "Tên", "Giờ VN", "Hình thức", "Thực thu", "Thực chi", "Cấn trừ", "Giá trị", "Mã đối soát", "Trạng thái", "Ghi chú", "Người giao dịch"]]
      names = User.where(id: (payments.pluck(:actor_id)+incomes.pluck(:actor_id)+expenses.pluck(:actor_id)).compact.uniq).pluck(:id,:username).to_h
      label = ->(r) { names[r.actor_id] || (r.actor_id ? "ID #{r.actor_id}" : "Không lưu") }
      actor_scope(payments).find_each do |r|
        rows << ["Thu lượt",r.id,r.visit_id,nil,r.paid_at.in_time_zone(Presenter::ZONE).strftime("%Y-%m-%d %H:%M"),r.payment_method,r.amount,0,0,r.amount,nil,"recorded",r.note,label.call(r)]
      end
      actor_scope(incomes).find_each do |r|
        rows << ["Thu khác",r.id,nil,r.name,r.received_at.in_time_zone(Presenter::ZONE).strftime("%Y-%m-%d %H:%M"),r.payment_method,r.voided_at ? 0 : r.amount,0,0,r.amount,r.reference,r.voided_at ? "voided" : "recorded",r.note,label.call(r)]
      end
      actor_scope(expenses).find_each do |r|
        rows << ["Chi #{r.category}",r.id,r.visit_id,r.name,r.spent_at.in_time_zone(Presenter::ZONE).strftime("%Y-%m-%d %H:%M"),r.payment_method,0,r.voided_at ? 0 : r.cash_amount,r.voided_at ? 0 : r.credit_amount,r.amount,r.reference,r.voided_at ? "voided" : "recorded",r.note,label.call(r)]
      end
      rows
    end
  end
end
