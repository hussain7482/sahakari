require "test_helper"

class LoansTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "gives a loan at the society rate" do
    give_loan(headers: @cashier_headers)

    assert_response :created
    assert_equal [ "LN-0001", "12.0", "8884.88", "2027-12-26", "100000.0", "active" ],
                 response.parsed_body.values_at("loan_number", "annual_rate", "emi", "end_date", "outstanding", "state")
    assert_equal [ -95_000, 100_000 ], [ ledgers(:sunrise_cash).balance, ledgers(:sunrise_loans).balance ]

    get "/loans/#{Loan.sole.id}", headers: @cashier_headers
    plan = response.parsed_body["schedule"]
    assert_equal [ 12, "2027-01-26", "1000.0", "0.0" ], [ plan.size, plan.first["due_date"], plan.first["interest"], plan.last["balance"] ]
  end

  test "a zero interest loan splits evenly" do
    give_loan(annual_rate: 0, principal: 1200)
    assert_equal "100.0", response.parsed_body["emi"]
  end

  test "rejects bad loans without posting" do
    { principal: 0, annual_rate: 101, period_months: 0, start_date: "2026-12-27", loan_type: "gold" }.each do |field, value|
      give_loan(field => value)
      assert_response :unprocessable_entity
      assert_equal [ field.to_s ], response.parsed_body["details"].keys
    end
    assert_equal [ 0, 0 ], [ Loan.count, Voucher.count ]
  end

  test "a repayment covers interest first and then reduces the loan" do
    loan = given(start_date: "2026-12-01")

    get "/loans/#{loan.id}/quote", params: { on: "2026-12-11" }, headers: @cashier_headers
    assert_equal %w[328.77 100328.77], response.parsed_body.values_at("interest_due", "payoff")

    repay(loan, amount: 10_328.77, date: "2026-12-11", headers: @cashier_headers)
    assert_response :created
    assert_equal "90000.0", response.parsed_body["outstanding"]
    assert_equal [ 328.77, 90_000 ], [ ledgers(:sunrise_loan_interest).balance, ledgers(:sunrise_loans).balance ]
  end

  test "interest that was not covered is carried forward without earning interest" do
    loan = given(start_date: "2026-12-01")
    repay(loan, amount: 100, date: "2026-12-11")
    assert_equal "100000.0", response.parsed_body["outstanding"]

    assert_equal 228.77, loan.reload.quote(Date.new(2026, 12, 11)).interest_due
    assert_equal 557.54, loan.quote(Date.new(2026, 12, 21)).interest_due
  end

  test "paying everything owed closes the loan" do
    loan = given(start_date: "2026-12-01")
    repay(loan, amount: loan.quote(Date.current).payoff.to_s)

    assert_equal [ "closed", "2026-12-26", "0.0" ], response.parsed_body.values_at("state", "closed_on", "payoff")
    assert_equal 0, ledgers(:sunrise_loans).balance
    repay(loan, amount: 1)
    assert_response :unprocessable_entity
  end

  test "refuses bad repayments" do
    loan = given(start_date: "2026-12-01")
    repay(loan, amount: 500, date: "2026-12-10")
    [ 0, -5, "abc", 1.005, 200_000 ].each do |amount|
      repay(loan, amount: amount)
      assert_response :unprocessable_entity, "amount #{amount}"
      assert_equal [ "amount" ], response.parsed_body["details"].keys
    end
    [ "2026-12-09", "2026-12-27" ].each do |date|
      repay(loan, amount: 10, date: date)
      assert_equal [ "date" ], response.parsed_body["details"].keys
    end
    assert_equal 1, loan.repayments.count
  end

  test "a loan is overdue when less was repaid than the plan expects" do
    on_time = given(start_date: "2026-10-26")
    behind = given(start_date: "2026-10-25")
    paid_up = given(start_date: "2026-10-25")
    repay(on_time, amount: on_time.emi, date: "2026-11-26")
    repay(behind, amount: behind.emi, date: "2026-11-25")
    repay(paid_up, amount: paid_up.emi * 2, date: "2026-11-25")
    month_end = given(start_date: "2026-08-31", period_months: 3, principal: 300, annual_rate: 0)
    repay(month_end, amount: 200, date: "2026-10-31")

    states = [ on_time, behind, paid_up, month_end ].map { |loan| loan.reload.state }
    assert_equal %w[active overdue active overdue], states
    get "/loans", params: { state: "overdue" }, headers: @cashier_headers
    assert_equal [ month_end.id, behind.id ], response.parsed_body["data"].pluck("id")
    assert_equal({ "all" => 4, "active" => 2, "overdue" => 2, "closed" => 0 }, response.parsed_body["counts"])
  end

  test "the list filter and the loan state agree on every day" do
    loans = %w[2026-05-31 2026-06-30 2026-08-29 2026-10-15].map { |date| given(start_date: date, principal: 700, annual_rate: 0, period_months: 7) }
    loans.each_with_index { |loan, index| repay(loan, amount: 100 * (index + 1)) }

    (0..100).each do |days|
      travel_to Time.zone.local(2026, 12, 26, 12) + days.days
      assert_equal loans.map(&:reload).select { |loan| loan.state == "overdue" }.map(&:id), Loan.overdue.order(:id).ids, Date.current.iso8601
    end
  end

  test "lends against a deposit up to the limit at its rate plus the premium" do
    deposit = open_fixed_deposit
    give_loan(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, principal: 9000.01)
    assert_equal [ "principal" ], response.parsed_body["details"].keys

    give_loan(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, principal: 9000)
    assert_response :created
    assert_equal [ "9.5", deposit.deposit_number ], [ response.parsed_body["annual_rate"], response.parsed_body.dig("fixed_deposit", "deposit_number") ]

    give_loan(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, principal: 100)
    assert_equal [ "fixed_deposit" ], response.parsed_body["details"].keys
  end

  test "a deposit loan needs the member's own running deposit" do
    deposit = open_fixed_deposit
    give_loan(loan_type: "fixed_deposit")
    assert_equal [ "fixed_deposit" ], response.parsed_body["details"].keys
    give_loan(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, member: :sunrise_lata, principal: 100)
    assert_equal [ "fixed_deposit" ], response.parsed_body["details"].keys
    give_loan(fixed_deposit_id: deposit.id, principal: 100)
    assert_equal [ "fixed_deposit" ], response.parsed_body["details"].keys
  end

  test "a deposit cannot be closed while its loan is running" do
    deposit = open_fixed_deposit
    loan = given(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, principal: 9000)

    close_fixed_deposit(deposit)
    assert_response :unprocessable_entity
    repay(loan, amount: 9000)
    close_fixed_deposit(deposit)
    assert_response :created

    reverse(loan.repayments.last.voucher)
    assert_response :unprocessable_entity
    assert loan.reload.closed_on
  end

  test "reversing the latest repayment restores the loan" do
    loan = given(start_date: "2026-12-01")
    repay(loan, amount: 100, date: "2026-12-11")
    before = loan.reload.attributes.except("updated_at")
    repay(loan, amount: loan.quote(Date.current).payoff.to_s)
    assert loan.reload.closed_on

    reverse(loan.repayments.first.voucher)
    assert_response :unprocessable_entity
    reverse(loan.repayments.last.voucher)
    assert_response :created
    assert_equal before, loan.reload.attributes.except("updated_at")
    assert_equal loan.outstanding, ledgers(:sunrise_loans).balance
    reverse(loan.vouchers.order(:id).first)
    assert_response :unprocessable_entity
  end

  test "shows a member's loans and keeps other societies out" do
    loan = given
    get "/members/#{members(:sunrise_ramesh).id}", headers: @cashier_headers
    assert_equal "100000.0", response.parsed_body["loans_outstanding"]

    lakeview_headers = staff_headers_for(users(:lakeview_admin))
    get "/loans/#{loan.id}", headers: lakeview_headers
    assert_response :not_found
    repay(loan, amount: 1, headers: lakeview_headers)
    assert_response :not_found
  end

  test "staff without loan permissions cannot give or repay" do
    manager_headers = staff_headers_for(users(:sunrise_staff_manager))
    give_loan(headers: manager_headers)
    assert_response :forbidden
    repay(given, amount: 1, headers: manager_headers)
    assert_response :forbidden
  end

  private
    def give_loan(member: :sunrise_ramesh, headers: @admin_headers, **details)
      post "/loans", headers: headers, as: :json, params: { loan: {
        loan_type: "personal", member_id: members(member).id, principal: 100_000, period_months: 12, start_date: "2026-12-26",
        pay_ledger_id: ledgers(:sunrise_cash).id, **details
      } }
    end

    def given(**details)
      give_loan(**details)
      assert_response :created
      Loan.last
    end

    def repay(loan, amount:, headers: @admin_headers, **details)
      post "/loans/#{loan.id}/repayments", headers: headers, as: :json,
                                           params: { amount: amount, pay_ledger_id: ledgers(:sunrise_cash).id, **details }
    end

    def open_fixed_deposit
      deposit = societies(:sunrise).fixed_deposits.new(member: members(:sunrise_ramesh), amount: 10_000, period_months: 12, start_date: Date.current)
      deposit.open!(pay_ledger: ledgers(:sunrise_cash), created_by: users(:sunrise_admin))
      deposit
    end

    def close_fixed_deposit(deposit)
      post "/fixed_deposits/#{deposit.id}/closure", params: { pay_ledger_id: ledgers(:sunrise_cash).id }, headers: @admin_headers, as: :json
    end

    def reverse(voucher)
      post "/vouchers/#{voucher.id}/reversal", headers: @admin_headers
    end
end
