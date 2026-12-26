require "test_helper"

class SettingsTest < ActionDispatch::IntegrationTest
  setup do
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "any staff member sees their own society's settings" do
    get "/settings", headers: @cashier_headers

    assert_response :success
    assert_equal "Sunrise Sahakari", response.parsed_body["name"]
    assert_equal [ { "period_months" => 12, "annual_rate" => "7.5" } ], response.parsed_body["fixed_deposit_rates"]
  end

  test "requires sign in" do
    get "/settings"
    assert_response :unauthorized
  end

  test "updates details without touching rates" do
    update_settings(name: "Sunrise Co-op", local_name: "ಸಹಕಾರಿ", early_closure_rate_cut: 1.25)

    assert_response :success
    society = societies(:sunrise).reload
    assert_equal [ "Sunrise Co-op", "ಸಹಕಾರಿ", 1.25 ], [ society.name, society.local_name, society.early_closure_rate_cut ]
    assert_equal 2, society.rate_slabs.count
  end

  test "replaces only the submitted deposit type's rates in this society" do
    update_settings(fixed_deposit_rates: [ { period_months: 24, annual_rate: 8 }, { period_months: 6, annual_rate: 6 } ])

    assert_response :success
    assert_equal [ 6, 24 ], response.parsed_body["fixed_deposit_rates"].pluck("period_months")
    assert_equal [ 12 ], response.parsed_body["recurring_deposit_rates"].pluck("period_months")
    assert_equal 1, societies(:lakeview).rate_slabs.count
  end

  test "an invalid rate leaves everything unchanged" do
    update_settings(name: "Changed", fixed_deposit_rates: [ { period_months: 12, annual_rate: 7 }, { period_months: 12, annual_rate: 8 } ])

    assert_response :unprocessable_entity
    assert_equal "Sunrise Sahakari", societies(:sunrise).reload.name
    assert_equal 7.5, societies(:sunrise).rate_slabs.fixed.sole.annual_rate
  end

  test "percentages above 100 are rejected" do
    update_settings(loan_interest_rate: 1000)

    assert_response :unprocessable_entity
    assert_equal [ "loan_interest_rate" ], response.parsed_body["details"].keys
  end

  test "the society code and active flag cannot be changed" do
    update_settings(code: "hijacked", active: false, phone: "0801234567")

    assert_response :success
    assert_equal [ "sunrise", true ], societies(:sunrise).reload.values_at(:code, :active)
  end

  test "staff without rates.manage cannot update" do
    update_settings(name: "Changed", headers: @cashier_headers)
    assert_response :forbidden
  end

  private
    def update_settings(headers: @admin_headers, **settings)
      patch "/settings", params: { settings: settings }, headers: headers, as: :json
    end
end
