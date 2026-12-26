require "test_helper"

class SearchTest < ActionDispatch::IntegrationTest
  setup do
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
    members(:sunrise_lata).update!(village: "Hosur")
  end

  test "finds members by name, number, place and mobile number" do
    { "lata" => nil, "m-0002" => nil, "hosur" => nil, "91234 56780" => "phone" }.each do |query, matched_on|
      assert_equal [ [ "member", "Lata Deshmukh", "M-0002 · Hosur", matched_on ] ],
                   hits(query).map { |hit| hit.values_at("kind", "title", "subtitle", "matched_on") }, query
    end
  end

  test "finds a member by the last four Aadhaar digits, for any staff" do
    [ @admin_headers, @cashier_headers ].each do |headers|
      assert_equal [ [ "Ramesh Patil", "aadhaar" ] ], hits("9012", headers: headers).map { |hit| hit.values_at("title", "matched_on") }
    end
  end

  test "the last four digits follow the Aadhaar number" do
    members(:sunrise_lata).update!(aadhaar_number: "2222 3333 4455")
    assert_equal [ "Lata Deshmukh" ], hits("4455").pluck("title")

    members(:sunrise_lata).update!(aadhaar_number: nil)
    assert_empty hits("4455")
  end

  test "full ID numbers work only for staff who may see them" do
    { "1234 5678 9012" => "aadhaar", "abcde1234f" => "pan" }.each do |query, matched_on|
      assert_equal [ [ "Ramesh Patil", matched_on ] ], hits(query).map { |hit| hit.values_at("title", "matched_on") }
      assert_empty hits(query, headers: @cashier_headers)

      get "/members", params: { q: query }, headers: @cashier_headers
      assert_empty response.parsed_body["data"]
    end
  end

  test "finds deposits by number and ledgers by name" do
    post "/fixed_deposits", headers: @admin_headers, as: :json, params: { fixed_deposit: {
      member_id: members(:sunrise_ramesh).id, amount: 1000, annual_rate: 7, period_months: 12,
      start_date: Date.current, pay_ledger_id: ledgers(:sunrise_cash).id
    } }
    assert_response :created

    assert_equal [ [ "fd", "FD-0001", "Ramesh Patil" ] ], hits("fd-0001").map { |hit| hit.values_at("kind", "title", "subtitle") }
    assert_equal [ [ "ledger", "Repairs", "Expense", "L-repairs" ] ],
                 hits("repair").map { |hit| hit.values_at("kind", "title", "subtitle", "code") }
  end

  test "stays inside the society and treats wildcards as text" do
    assert_empty hits("Sita")
    [ "", "  ", "%", "_" ].each { |query| assert_empty hits(query), query.inspect }
  end

  test "the members list searches the same way without exposing the stored digits" do
    get "/members", params: { q: "9012" }, headers: @cashier_headers

    member = response.parsed_body["data"].sole
    assert_equal [ "Ramesh Patil", "aadhaar", "XXXX-XXXX-9012" ], member.values_at("full_name", "matched_on", "aadhaar_number")
    assert_not_includes member.keys, "aadhaar_last_four"
  end

  test "search text is kept out of the logs" do
    get "/search", params: { q: "123456789012" }, headers: @admin_headers
    assert_equal "/search?q=[FILTERED]", request.filtered_path
  end

  private
    def hits(query, headers: @admin_headers)
      get "/search", params: { q: query }, headers: headers
      assert_response :ok
      response.parsed_body["hits"]
    end
end
