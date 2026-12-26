require "test_helper"

class LoanApplicationsTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "saves an application with guarantors and gives no money" do
    apply(guarantors: [ { member_id: members(:sunrise_lata).id }, { name: "Anil Joshi", phone: "98220 11223" } ], community: "General")

    assert_response :created
    assert_equal [ "LA-0001", "pending", "12.0" ], response.parsed_body.values_at("application_number", "status", "annual_rate")
    assert_equal [ "Lata Deshmukh", "Anil Joshi" ], response.parsed_body["guarantors"].pluck("name")
    assert_equal "General", response.parsed_body["community"]
    assert_not_includes LoanApplication.connection.select_value("SELECT community FROM loan_applications"), "General"
    assert_equal 0, Voucher.count
  end

  test "rejects bad applications" do
    { amount: 0, period_months: 121, purpose: " ", monthly_income: -1, loan_type: "gold" }.each do |field, value|
      apply(field => value)
      assert_response :unprocessable_entity
      assert_equal [ field.to_s ], response.parsed_body["details"].keys
    end
    lata = { member_id: members(:sunrise_lata).id }
    [ [ { member_id: members(:sunrise_ramesh).id } ], [ lata, lata ], [ { name: "A" }, { name: "B" }, { name: "C" } ] ].each do |guarantors|
      apply(guarantors: guarantors)
      assert_response :unprocessable_entity
    end
    apply(guarantors: [ { member_id: members(:lakeview_sita).id } ])
    assert_response :not_found
    assert_equal [ 0, 0 ], [ LoanApplication.count, LoanGuarantor.count ]
  end

  test "editing replaces guarantors only when they are sent" do
    application = applied(guarantors: [ { name: "Anil Joshi" } ])
    edit(application, amount: 60_000)
    assert_equal [ "Anil Joshi" ], response.parsed_body["guarantors"].pluck("name")
    edit(application, guarantors: [ { name: "Asha" } ])
    assert_equal [ "Asha" ], response.parsed_body["guarantors"].pluck("name")
    edit(application, guarantors: [])
    assert_empty response.parsed_body["guarantors"]
  end

  test "sanctioning gives the loan on the approved terms" do
    application = applied
    sanction(application, amount: 40_000, sanctioned_by: "board")

    assert_response :created
    assert_equal [ "sanctioned", "board", "2026-12-26" ], response.parsed_body.values_at("status", "sanctioned_by", "sanctioned_on")
    loan = Loan.sole
    assert_equal [ 40_000, 24, 12, loan.id ], [ loan.principal, loan.period_months, loan.annual_rate, application.reload.loan_id ]
    assert_equal(-35_000, ledgers(:sunrise_cash).balance)

    sanction(application)
    assert_response :unprocessable_entity
    assert_equal 1, Loan.count
    edit(application, amount: 1)
    assert_response :unprocessable_entity
    edit(application, report: "Verified")
    assert_response :success
    delete "/loan_applications/#{application.id}", headers: @cashier_headers
    assert_response :unprocessable_entity
  end

  test "a failed sanction leaves the application pending" do
    application = applied(application_date: "2026-12-20")
    [ { amount: 0 }, { date: "2026-12-19" }, { pay_ledger_id: ledgers(:sunrise_fd).id }, { sanctioned_by: "friend" } ].each do |details|
      sanction(application, **details)
      assert_response :unprocessable_entity, details.to_s
    end
    assert_equal [ "pending", 0, 0 ], [ application.reload.status, Loan.count, Voucher.count ]
  end

  test "a rejected application can be reconsidered" do
    application = applied
    post "/loan_applications/#{application.id}/rejection", params: { reason: "Late repayments" }, headers: @cashier_headers, as: :json
    assert_equal [ "rejected", "Late repayments" ], response.parsed_body.values_at("status", "rejection_reason")
    sanction(application)
    assert_response :unprocessable_entity

    delete "/loan_applications/#{application.id}/rejection", headers: @cashier_headers
    assert_equal [ "pending", nil ], response.parsed_body.values_at("status", "rejection_reason")
    sanction(application)
    assert_response :created
  end

  test "shows the member's commitments and lists by status" do
    sanction(applied(member_id: members(:sunrise_lata).id, guarantors: [ { member_id: members(:sunrise_ramesh).id } ]))
    application = applied

    get "/loan_applications/#{application.id}", headers: @cashier_headers
    assert_empty response.parsed_body["member_loans"]
    assert_equal [ "Lata Deshmukh" ], response.parsed_body["guaranteed_loans"].pluck("borrower")

    get "/loan_applications", params: { status: "pending" }, headers: @cashier_headers
    assert_equal [ application.id ], response.parsed_body["data"].pluck("id")
    assert_equal({ "all" => 2, "pending" => 1, "sanctioned" => 1, "rejected" => 0 }, response.parsed_body["counts"])
  end

  test "an application against a deposit needs that member's deposit" do
    apply(loan_type: "fixed_deposit")
    assert_equal [ "fixed_deposit" ], response.parsed_body["details"].keys

    deposit = societies(:sunrise).fixed_deposits.new(member: members(:sunrise_ramesh), amount: 10_000, period_months: 12, start_date: Date.current)
    deposit.open!(pay_ledger: ledgers(:sunrise_cash), created_by: users(:sunrise_admin))
    application = applied(loan_type: "fixed_deposit", fixed_deposit_id: deposit.id, amount: 9500)
    assert_equal 9.5, application.annual_rate
    sanction(application)
    assert_equal [ "principal" ], response.parsed_body["details"].keys
    sanction(application, amount: 9000)
    assert_response :created
  end

  test "keeps other societies and staff without permission out" do
    application = applied
    sanction(application, headers: staff_headers_for(users(:lakeview_admin)))
    assert_response :not_found
    sanction(application, headers: staff_headers_for(users(:sunrise_staff_manager)))
    assert_response :forbidden
  end

  private
    def apply(headers: @cashier_headers, **details)
      post "/loan_applications", headers: headers, as: :json, params: { loan_application: {
        member_id: members(:sunrise_ramesh).id, loan_type: "personal", amount: 50_000, period_months: 24,
        application_date: "2026-12-26", purpose: "Shop repairs", **details
      } }
    end

    def applied(**details)
      apply(**details)
      assert_response :created
      LoanApplication.last
    end

    def edit(application, **details)
      patch "/loan_applications/#{application.id}", params: { loan_application: details }, headers: @cashier_headers, as: :json
    end

    def sanction(application, headers: @cashier_headers, **details)
      post "/loan_applications/#{application.id}/sanction", headers: headers, as: :json,
                                                             params: { pay_ledger_id: ledgers(:sunrise_cash).id, **details }
    end
end
