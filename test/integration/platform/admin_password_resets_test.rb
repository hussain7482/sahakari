require "test_helper"

class PlatformAdminPasswordResetsTest < ActionDispatch::IntegrationTest
  setup do
    PlatformAdmin.create!(name: "Team", email: "team@example.com", password: "secret-pass-1")
    post "/platform/session", params: { email: "team@example.com", password: "secret-pass-1" }, as: :json
    @headers = { "Authorization" => "Bearer #{response.parsed_body.fetch('token')}" }
    @society = societies(:sunrise)
    @admin = users(:sunrise_admin)
  end

  test "lists only the active admins of the society" do
    get "/platform/societies/#{@society.id}/admins", headers: @headers

    assert_response :ok
    assert_equal [ "sunrise.admin" ], response.parsed_body["data"].pluck("username")
    assert_not_includes response.body, "password_digest"
  end

  test "a reset replaces the password and signs the admin out everywhere" do
    old_headers = staff_headers_for(@admin)
    reset(@admin)
    assert_response :created
    temporary_password = response.parsed_body.fetch("temporary_password")

    get "/me", headers: old_headers
    assert_response :unauthorized
    assert_equal 401, sign_in(SessionTestHelper::FIXTURE_PASSWORD)
    assert_equal 200, sign_in(temporary_password)
    assert response.parsed_body["must_change_password"]
  end

  test "staff, switched off admins and admins of another society cannot be reset here" do
    users(:sunrise_admin).update_column(:active, false)

    [ users(:sunrise_cashier), users(:sunrise_admin), users(:lakeview_admin) ].each do |user|
      assert_no_changes -> { user.reload.password_digest } do
        reset(user)
        assert_response :not_found
      end
    end
  end

  test "a society admin cannot use the platform reset" do
    reset(@admin, headers: staff_headers_for(users(:lakeview_admin)))
    assert_response :unauthorized
  end

  private
    def reset(user, headers: @headers)
      post "/platform/societies/#{@society.id}/admins/#{user.id}/password_reset", headers: headers
    end

    def sign_in(password)
      post "/session", params: { society_code: "sunrise", username: "sunrise.admin", password: password }, as: :json
    end
end
