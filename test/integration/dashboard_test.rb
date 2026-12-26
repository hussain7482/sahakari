require "test_helper"

class DashboardTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "a new society sees its setup steps and nothing to do" do
    dashboard = dashboard_for(staff_headers_for(users(:lakeview_admin)))

    assert_equal({ "details_filled" => false, "opening_balances_entered" => false,
                   "member_added" => true, "deposit_opened" => false }, dashboard["setup"])
    assert_equal [ 1, [], 0, [] ], dashboard.values_at("members", "attention", "attention_count", "recent")
  end

  test "totals come from the books of this society only" do
    open_fd(amount: 1000)
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300)
    post_voucher(ledgers(:sunrise_repairs), ledgers(:sunrise_cash), 120)

    dashboard = dashboard_for(@admin_headers)
    assert_equal %w[6180.0 1000.0 180.0], dashboard.values_at("cash_and_bank", "member_deposits", "profit_this_year")
    assert_equal %w[money_out money_in money_in], dashboard["recent"].pluck("kind")
    assert dashboard["setup"].values_at("opening_balances_entered", "deposit_opened").all?
    assert_equal "0.0", dashboard_for(staff_headers_for(users(:lakeview_admin)))["cash_and_bank"].to_d.to_s
  end

  test "profit covers only the current financial year" do
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300)
    move_to_next_financial_year
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 50)

    assert_equal 50, dashboard_for(@admin_headers)["profit_this_year"].to_d
  end

  test "opening income and expense count in the year the books start" do
    ledgers(:sunrise_admission).update!(opening_balance: 500)
    ledgers(:sunrise_repairs).update!(opening_balance: 200)
    assert_equal 300, dashboard_for(@admin_headers)["profit_this_year"].to_d

    move_to_next_financial_year
    assert_equal 0, dashboard_for(@admin_headers)["profit_this_year"].to_d
  end

  test "deposits that need action are listed with matured ones first" do
    open_fd(start_date: "2026-12-26", period_months: 12)
    open_fd(start_date: "2026-07-10", period_months: 6)
    open_rd(start_date: "2026-11-15", period_months: 12)
    open_rd(start_date: "2026-09-20", period_months: 3)
    open_fd(start_date: "2026-06-26", period_months: 6)

    dashboard = dashboard_for(@admin_headers)
    assert_equal %w[fd_matured rd_matured rd_due fd_soon], dashboard["attention"].pluck("kind")
    assert_equal 4, dashboard["attention_count"]

    due = dashboard["attention"].third
    assert_equal [ "Ramesh Patil", "2026-11-15", "1000.0", 2, 2 ],
                 due.values_at("member_name", "date", "amount", "due_count", "late_count")
  end

  test "the list is capped but the count is not" do
    (Dashboard::ATTENTION_LIMIT + 1).times { open_fd(start_date: "2026-06-26", period_months: 6, amount: 10) }

    dashboard = dashboard_for(@admin_headers)
    assert_equal [ 20, 21 ], [ dashboard["attention"].size, dashboard["attention_count"] ]
  end

  test "a cashier sees work to do but no balances or entries" do
    open_fd(start_date: "2026-06-26", period_months: 6)

    dashboard = dashboard_for(@cashier_headers)
    assert_equal [ nil, nil, nil, [] ], dashboard.values_at("cash_and_bank", "member_deposits", "profit_this_year", "recent")
    assert_equal 1, dashboard["attention"].size
  end

  test "needs a signed in user" do
    get "/dashboard"
    assert_response :unauthorized
  end

  private
    def move_to_next_financial_year
      travel_to Time.zone.local(2027, 4, 1, 12)
      @admin_headers = staff_headers_for(users(:sunrise_admin))
    end

    def dashboard_for(headers)
      get "/dashboard", headers: headers
      assert_response :ok
      response.parsed_body
    end

    def open_fd(amount: 1000, period_months: 12, start_date: "2026-12-26")
      post_as_admin "/fixed_deposits", fixed_deposit: {
        member_id: members(:sunrise_ramesh).id, amount: amount, annual_rate: 7, period_months: period_months,
        start_date: start_date, pay_ledger_id: ledgers(:sunrise_cash).id
      }
    end

    def open_rd(start_date:, period_months:)
      post_as_admin "/recurring_deposits", recurring_deposit: {
        member_id: members(:sunrise_ramesh).id, monthly_amount: 500, annual_rate: 6, period_months: period_months, start_date: start_date
      }
    end

    def post_voucher(debit_ledger, credit_ledger, amount)
      post_as_admin "/vouchers", voucher: {
        voucher_date: Date.current, narration: "Test entry", amount: amount,
        debit_ledger_id: debit_ledger.id, credit_ledger_id: credit_ledger.id
      }
    end

    def post_as_admin(path, params)
      post path, params: params, headers: @admin_headers, as: :json
      assert_response :created
    end
end
