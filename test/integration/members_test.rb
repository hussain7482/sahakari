require "test_helper"

class MembersTest < ActionDispatch::IntegrationTest
  setup do
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "lists only the current society's members" do
    get "/members", headers: @cashier_headers

    assert_response :success
    assert_equal %w[M-0001 M-0002], response.parsed_body["data"].pluck("member_number")
    assert_equal 2, response.parsed_body.dig("pagination", "count")
  end

  test "searches by name, member number or phone" do
    [ "ramesh", "M-0001", "98765" ].each do |query|
      get "/members", params: { q: query }, headers: @cashier_headers
      assert_equal [ "Ramesh Patil" ], response.parsed_body["data"].pluck("full_name"), "query #{query}"
    end
  end

  test "staff with members.view_kyc see full KYC numbers" do
    get "/members/#{members(:sunrise_ramesh).id}", headers: @admin_headers

    assert_equal "123456789012", response.parsed_body["aadhaar_number"]
    assert_equal "ABCDE1234F", response.parsed_body["pan_number"]
  end

  test "staff without members.view_kyc see masked KYC numbers" do
    get "/members/#{members(:sunrise_ramesh).id}", headers: @cashier_headers

    assert_equal "XXXX-XXXX-9012", response.parsed_body["aadhaar_number"]
    assert_equal "XXXXXX234F", response.parsed_body["pan_number"]
  end

  test "creating a member assigns the next member number for the society" do
    post "/members", params: { member: { full_name: "  Anil   Joshi ", phone: "98220 11223" } },
                     headers: @cashier_headers, as: :json

    assert_response :created
    assert_equal "M-0003", response.parsed_body["member_number"]
    assert_equal "Anil Joshi", response.parsed_body["full_name"]
    assert_equal "9822011223", response.parsed_body["phone"]
    assert_equal Date.current.iso8601, response.parsed_body["joined_on"]
  end

  test "KYC numbers are stored encrypted" do
    post "/members", params: { member: { full_name: "Anil Joshi", aadhaar_number: "1111 2222 3333" } },
                     headers: @admin_headers, as: :json

    raw = Member.connection.select_value("SELECT aadhaar_number FROM members WHERE id = #{response.parsed_body['id'].to_i}")
    assert_not_includes raw, "111122223333"
    assert_equal "111122223333", Member.find(response.parsed_body["id"]).aadhaar_number
  end

  test "the same Aadhaar cannot be registered twice in one society but can in another" do
    post "/members", params: { member: { full_name: "Duplicate", aadhaar_number: "123456789012" } },
                     headers: @admin_headers, as: :json
    assert_response :unprocessable_entity

    post "/members", params: { member: { full_name: "Elsewhere", aadhaar_number: "999988887777" } },
                     headers: @admin_headers, as: :json
    assert_response :created
  end

  test "staff without members.view_kyc cannot set KYC numbers" do
    post "/members", params: { member: { full_name: "Anil Joshi", aadhaar_number: "111122223333" } },
                     headers: @cashier_headers, as: :json

    assert_response :forbidden
    assert_equal "view_kyc?", response.parsed_body["action"]
  end

  test "invalid details are rejected" do
    post "/members", params: { member: { full_name: "", phone: "12345", pan_number: "BAD" } },
                     headers: @admin_headers, as: :json

    assert_response :unprocessable_entity
    assert_equal %w[full_name pan_number phone].sort, response.parsed_body["details"].keys.sort
  end

  test "staff without members.create or members.edit are forbidden" do
    manager_headers = staff_headers_for(users(:sunrise_staff_manager))

    post "/members", params: { member: { full_name: "Anil Joshi" } }, headers: manager_headers, as: :json
    assert_response :forbidden

    patch "/members/#{members(:sunrise_lata).id}", params: { member: { phone: "9000000000" } },
                                                   headers: manager_headers, as: :json
    assert_response :forbidden
  end

  test "updates a member's details" do
    patch "/members/#{members(:sunrise_lata).id}", params: { member: { nominee_name: "Asha Deshmukh", nominee_relation: "daughter" } },
                                                   headers: @cashier_headers, as: :json

    assert_response :success
    assert_equal "Asha Deshmukh", members(:sunrise_lata).reload.nominee_name
  end

  test "another society's members are not found" do
    get "/members/#{members(:lakeview_sita).id}", headers: @admin_headers
    assert_response :not_found

    patch "/members/#{members(:lakeview_sita).id}", params: { member: { full_name: "Hijacked" } },
                                                    headers: @admin_headers, as: :json
    assert_response :not_found
  end

  test "lists are paginated with a client-chosen page size" do
    get "/members", params: { limit: 1, page: 2 }, headers: @cashier_headers

    assert_response :success
    assert_equal [ "M-0002" ], response.parsed_body["data"].pluck("member_number")
    assert_equal({ "page" => 2, "limit" => 1, "count" => 2, "last" => 2, "previous" => 1 }, response.parsed_body["pagination"])
  end

  test "a page past the end is empty and an invalid page falls back to the first" do
    get "/members", params: { page: 99 }, headers: @cashier_headers
    assert_response :success
    assert_empty response.parsed_body["data"]

    get "/members", params: { page: "abc" }, headers: @cashier_headers
    assert_equal 1, response.parsed_body.dig("pagination", "page")
  end
end
