require "test_helper"

class LedgersTest < ActionDispatch::IntegrationTest
  setup do
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "lists only the current society's ledgers" do
    get "/ledgers", headers: @cashier_headers

    assert_response :success
    assert_equal societies(:sunrise).ledgers.pluck(:id).sort, response.parsed_body["data"].pluck("id").sort
    assert_not response.parsed_body["data"].first.key?("balance")
  end

  test "filters by ledger type" do
    get "/ledgers", params: { ledger_type: "expense" }, headers: @cashier_headers
    assert_equal [ "Interest on Deposits", "Repairs" ], response.parsed_body["data"].pluck("name")
  end

  test "creates a custom ledger with the next code" do
    create_ledger(name: "  Office  Tea ", ledger_type: "expense", system_locked: true)

    assert_response :created
    assert_equal [ "L-0001", "Office Tea", false, true ],
                 response.parsed_body.values_at("code", "name", "system_locked", "manual_entry_allowed")
  end

  test "a new bank account is not open to manual entries" do
    create_ledger(name: "District Bank", ledger_type: "asset", subtype: "bank", opening_balance: 2500)

    assert_response :created
    assert_equal false, response.parsed_body["manual_entry_allowed"]
    assert_equal "2500.0", response.parsed_body["opening_balance"]
  end

  test "invalid ledgers are rejected without using up a code" do
    create_ledger(name: "repairs", ledger_type: "nonsense", opening_balance: "abc")
    assert_response :unprocessable_entity
    assert_equal %w[ledger_type name opening_balance], response.parsed_body["details"].keys.sort

    create_ledger(name: "Odd", ledger_type: "income", subtype: "cash")
    assert_equal [ "subtype" ], response.parsed_body["details"].keys
    assert_equal 0, number_sequences(:sunrise_ledgers).reload.last_value
  end

  test "updates a custom ledger but not its type" do
    patch "/ledgers/#{ledgers(:sunrise_repairs).id}", params: { ledger: { name: "Building Repairs", ledger_type: "income" } },
                                                      headers: @admin_headers, as: :json

    assert_response :success
    assert_equal [ "Building Repairs", "expense" ], ledgers(:sunrise_repairs).reload.values_at(:name, :ledger_type)
  end

  test "a built-in ledger accepts an opening balance but not a new name" do
    path = "/ledgers/#{ledgers(:sunrise_cash).id}"

    patch path, params: { ledger: { opening_balance: 750.5 } }, headers: @admin_headers, as: :json
    assert_response :success
    assert_equal 750.5, ledgers(:sunrise_cash).reload.opening_balance

    patch path, params: { ledger: { name: "Wallet" } }, headers: @admin_headers, as: :json
    assert_response :unprocessable_entity
  end

  test "deletes an unused custom ledger" do
    delete "/ledgers/#{ledgers(:sunrise_repairs).id}", headers: @admin_headers

    assert_response :no_content
    assert_not Ledger.exists?(ledgers(:sunrise_repairs).id)
  end

  test "built-in ledgers and ledgers with an opening balance cannot be deleted" do
    ledgers(:sunrise_repairs).update!(opening_balance: 10)

    [ ledgers(:sunrise_cash), ledgers(:sunrise_repairs) ].each do |ledger|
      delete "/ledgers/#{ledger.id}", headers: @admin_headers
      assert_response :unprocessable_entity
      assert_equal "cannot_delete", response.parsed_body["error"]
      assert Ledger.exists?(ledger.id)
    end
  end

  test "another society's ledgers are not found" do
    path = "/ledgers/#{ledgers(:lakeview_cash).id}"

    get path, headers: @admin_headers
    assert_response :not_found
    patch path, params: { ledger: { opening_balance: 1 } }, headers: @admin_headers, as: :json
    assert_response :not_found
    delete path, headers: @admin_headers
    assert_response :not_found
  end

  test "staff without ledgers.manage cannot change ledgers" do
    create_ledger(name: "Tea", ledger_type: "expense", headers: @cashier_headers)
    assert_response :forbidden
    patch "/ledgers/#{ledgers(:sunrise_repairs).id}", params: { ledger: { name: "Tea" } }, headers: @cashier_headers, as: :json
    assert_response :forbidden
    delete "/ledgers/#{ledgers(:sunrise_repairs).id}", headers: @cashier_headers
    assert_response :forbidden
  end

  private
    def create_ledger(headers: @admin_headers, **ledger)
      post "/ledgers", params: { ledger: ledger }, headers: headers, as: :json
    end
end
