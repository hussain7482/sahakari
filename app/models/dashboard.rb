class Dashboard
  ATTENTION_LIMIT = 20
  RECENT_LIMIT = 8

  def initialize(society)
    @society = society
  end

  def setup
    { details_filled: @society.address.present? && @society.phone.present?,
      opening_balances_entered: @society.ledgers.where.not(opening_balance: 0).exists?,
      member_added: @society.members.exists?,
      deposit_opened: @society.fixed_deposits.exists? || @society.recurring_deposits.exists? }
  end

  def member_count = @society.members.active.count
  def cash_and_bank = total_balance(@society.ledgers.where.not(subtype: nil))
  def member_deposits = total_balance(@society.ledgers.where(code: [ Ledger::FIXED_DEPOSITS, Ledger::RECURRING_DEPOSITS ]))

  def profit_this_year
    today = Date.current
    ProfitAndLoss.new(@society, from: @society.financial_year_start(today), to: today).net
  end

  def recent_vouchers = @society.vouchers.order(id: :desc).limit(RECENT_LIMIT)
  def attention_count = attention_groups.values.sum(&:count)

  def attention
    attention_groups.reduce([]) do |items, (kind, deposits)|
      remaining = ATTENTION_LIMIT - items.size
      next items if remaining.zero?
      items + deposits.includes(:member).limit(remaining).map { |deposit| [ kind, deposit ] }
    end
  end

  private
    def attention_groups
      fixed, recurring = @society.fixed_deposits, @society.recurring_deposits
      @attention_groups ||= {
        fd_matured: fixed.matured.order(:maturity_date, :id),
        rd_matured: recurring.matured.includes(:installments).order(:maturity_date, :id),
        rd_due: recurring.with_dues.by_next_due,
        fd_soon: fixed.active.due_soon.order(:maturity_date, :id)
      }
    end

    def total_balance(ledgers) = ledgers.with_net_debit.to_a.sum(0.to_d, &:balance)
end
