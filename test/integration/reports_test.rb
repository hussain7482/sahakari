require "test_helper"

class ReportsTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
  end

  test "profit and loss lists income and expenses of the period" do
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300)
    post_voucher(ledgers(:sunrise_repairs), ledgers(:sunrise_cash), 120)
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 999, date: "2026-11-30")

    report = report_for("/reports/profit_and_loss?from=2026-12-01&to=2026-12-31")
    assert_equal %w[300.0 120.0 180.0], report.values_at("total_income", "total_expense", "net")
    assert_equal [ [ "Admission Fees", "300.0" ] ], lines(report["income"])
    assert_equal [ [ "Repairs", "120.0" ] ], lines(report["expense"])
  end

  test "profit and loss defaults to the financial year so far" do
    report = report_for("/reports/profit_and_loss")
    assert_equal %w[2026-04-01 2026-12-26], report.values_at("from", "to")
    assert_equal [ [], [] ], report.values_at("income", "expense")
  end

  test "a loss is negative" do
    post_voucher(ledgers(:sunrise_repairs), ledgers(:sunrise_cash), 120)
    assert_equal "-120.0", report_for("/reports/profit_and_loss")["net"]
  end

  test "opening income counts only in a period that includes the books start date" do
    ledgers(:sunrise_admission).update!(opening_balance: 500)

    assert_equal 500, report_for("/reports/profit_and_loss?from=2026-04-01&to=2027-03-31")["net"].to_d
    assert_equal 0, report_for("/reports/profit_and_loss?from=2026-12-01&to=2026-12-31")["net"].to_d
  end

  test "both sides of the balance sheet match when opening balances do" do
    ledgers(:sunrise_share).update!(opening_balance: 5000)
    open_fd(amount: 2000)
    give_loan(principal: 1500)
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300)
    post_voucher(ledgers(:sunrise_repairs), ledgers(:sunrise_cash), 120)

    sheet = report_for("/reports/balance_sheet")
    assert_equal({ "Cash in Hand" => "5680.0", "Loans to Members" => "1500.0" }, lines(sheet["assets"]).to_h)
    assert_equal({ "Members' Fixed Deposits" => "2000.0", "Share Capital" => "5000.0" }, lines(sheet["liabilities"]).to_h)
    assert_equal %w[180.0 0.0 7180.0 7180.0],
                 sheet.values_at("profit", "opening_difference", "total_assets", "total_liabilities")
  end

  test "a difference in opening balances is shown on its own" do
    sheet = report_for("/reports/balance_sheet")
    assert_equal %w[5000.0 5000.0 5000.0], sheet.values_at("opening_difference", "total_assets", "total_liabilities")
  end

  test "the balance sheet leaves out entries after its date" do
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300, date: "2026-12-20")

    assert_equal 0, report_for("/reports/balance_sheet?on=2026-12-19")["profit"].to_d
    assert_equal 300, report_for("/reports/balance_sheet?on=2026-12-20")["profit"].to_d
  end

  test "reports show only the books of the signed in society" do
    post_voucher(ledgers(:sunrise_cash), ledgers(:sunrise_admission), 300)
    lakeview_headers = staff_headers_for(users(:lakeview_admin))

    assert_equal 0, report_for("/reports/profit_and_loss", headers: lakeview_headers)["net"].to_d
    assert_empty report_for("/reports/balance_sheet", headers: lakeview_headers)["assets"]
  end

  test "bad dates are refused" do
    get "/reports/profit_and_loss?from=2026-12-31&to=2026-12-01", headers: @admin_headers
    assert_response :unprocessable_entity
    assert_equal [ "from" ], response.parsed_body["details"].keys

    get "/reports/balance_sheet?on=31-12-2026", headers: @admin_headers
    assert_response :bad_request
  end

  test "reports need permission" do
    cashier_headers = staff_headers_for(users(:sunrise_cashier))
    %w[/reports/profit_and_loss /reports/balance_sheet].each do |path|
      get path, headers: cashier_headers
      assert_response :forbidden
    end
  end

  private
    def report_for(path, headers: @admin_headers)
      get path, headers: headers
      assert_response :ok
      response.parsed_body
    end

    def lines(rows) = rows.map { |row| [ row["ledger"]["name"], row["amount"] ] }

    def post_voucher(debit_ledger, credit_ledger, amount, date: "2026-12-26")
      post_as_admin "/vouchers", voucher: {
        voucher_date: date, narration: "Test entry", amount: amount,
        debit_ledger_id: debit_ledger.id, credit_ledger_id: credit_ledger.id
      }
    end

    def open_fd(amount:)
      post_as_admin "/fixed_deposits", fixed_deposit: {
        member_id: members(:sunrise_ramesh).id, amount: amount, annual_rate: 7, period_months: 12,
        start_date: "2026-12-26", pay_ledger_id: ledgers(:sunrise_cash).id
      }
    end

    def give_loan(principal:)
      post_as_admin "/loans", loan: {
        member_id: members(:sunrise_ramesh).id, loan_type: "personal", principal: principal, annual_rate: 12,
        period_months: 12, start_date: "2026-12-26", pay_ledger_id: ledgers(:sunrise_cash).id
      }
    end

    def post_as_admin(path, params)
      post path, params: params, headers: @admin_headers, as: :json
      assert_response :created
    end
end
