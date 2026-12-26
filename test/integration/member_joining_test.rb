require "test_helper"

class MemberJoiningTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "joining money is posted as one voucher" do
    join_member(share_money: 500, admission_fee: 50, headers: @cashier_headers)

    assert_response :created
    voucher = Voucher.sole
    assert_equal [ 550, "money_in", Member.find(response.parsed_body["id"]) ], [ voucher.amount, voucher.kind, voucher.source ]
    assert_equal [ 5550, 500, 50 ], %i[sunrise_cash sunrise_share sunrise_admission].map { |name| ledgers(name).balance }

    get "/members/#{voucher.source_id}", headers: @cashier_headers
    assert_equal "500.0", response.parsed_body.dig("savings", "share_money")

    post "/vouchers/#{voucher.id}/reversal", headers: @admin_headers
    assert_response :created
    assert_equal 0, voucher.source.share_money
  end

  test "zero joining money posts nothing" do
    join_member(share_money: 0, admission_fee: 0)
    assert_response :created
    assert_equal 0, Voucher.count
  end

  test "bad joining money creates neither member nor voucher" do
    assert_no_difference [ "Member.count", "Voucher.count" ] do
      join_member(share_money: -1, admission_fee: 0)
      assert_equal [ "share_money" ], response.parsed_body["details"].keys
      join_member(share_money: 10, admission_fee: 0, pay_ledger: :sunrise_repairs)
      assert_equal [ "pay_ledger_id" ], response.parsed_body["details"].keys
      join_member(share_money: 10, admission_fee: 0, pay_ledger: :lakeview_cash)
      assert_equal [ "pay_ledger_id" ], response.parsed_body["details"].keys
      join_member(share_money: 10, admission_fee: 0, membership_type: "nominal")
      assert_equal [ "share_money" ], response.parsed_body["details"].keys
      join_member(share_money: 10, admission_fee: 0, joined_on: "2026-03-01")
      assert_equal [ "joined_on" ], response.parsed_body["details"].keys
    end
  end

  test "checks the new profile fields" do
    post "/members", headers: @admin_headers, as: :json, params: { member: {
      full_name: "Anil", date_of_birth: "2010-01-01", bank_account_number: "123456789", voter_id_number: "X1",
      nominee_date_of_birth: "2015-01-01", membership_type: "gold", marital_status: "unsure"
    } }

    assert_response :unprocessable_entity
    assert_equal %w[bank_ifsc date_of_birth marital_status membership_type nominee_guardian_name voter_id_number],
                 response.parsed_body["details"].keys.sort
  end

  test "bank account and voter ID are encrypted and masked without KYC access" do
    post "/members", headers: @admin_headers, as: :json, params: { member: {
      full_name: "Anil", bank_account_number: "123456789012", bank_ifsc: "sbin0001234", voter_id_number: "abc1234567"
    } }
    assert_response :created
    assert_equal "ABC1234567", response.parsed_body["voter_id_number"]
    member_id = response.parsed_body["id"]
    assert_not_includes Member.connection.select_value("SELECT bank_account_number FROM members WHERE id = #{member_id.to_i}"), "123456789012"

    get "/members/#{member_id}", headers: @cashier_headers
    assert_equal %w[XXXXXXXX9012 XXXXXX4567], response.parsed_body.values_at("bank_account_number", "voter_id_number")

    patch "/members/#{member_id}", params: { member: { bank_account_number: "999999999" } }, headers: @cashier_headers, as: :json
    assert_response :forbidden
  end

  test "staff can have a name" do
    patch "/users/#{users(:sunrise_cashier).id}", params: { user: { name: "Asha" } }, headers: @admin_headers, as: :json
    assert_equal "Asha", response.parsed_body["name"]
  end

  private
    def join_member(share_money:, admission_fee:, pay_ledger: :sunrise_cash, headers: @admin_headers, **details)
      post "/members", headers: headers, as: :json, params: {
        member: { full_name: "Anil Joshi", **details },
        joining: { share_money: share_money, admission_fee: admission_fee, pay_ledger_id: ledgers(pay_ledger).id }
      }
    end
end
