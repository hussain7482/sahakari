require "test_helper"

class SessionsTest < ActionDispatch::IntegrationTest
  setup do
    result = SocietyOnboarding.new(
      society_params: { name: "Demo Sangha", code: "demo", books_start_date: "2026-04-01" },
      admin_username: "admin"
    ).call
    @society, @user, @temp = result.society, result.admin, result.temporary_password
  end

  def login(password: @temp, code: "demo", username: "admin")
    post "/session", params: { society_code: code, username: username, password: password }, as: :json
  end

  def bearer = { "Authorization" => "Bearer #{response.parsed_body['token']}" }

  test "sign in returns a token and /me works, but a new user must change the password" do
    login
    assert_response :success
    assert response.parsed_body["must_change_password"]
    headers = bearer
    get "/me", headers: headers
    assert_response :success
    assert_equal "Admin", response.parsed_body["role"]["name"]
    assert_equal "demo", response.parsed_body["society"]["code"]
  end

  test "only the token hash is stored" do
    login
    assert_nil Session.find_by(token_digest: response.parsed_body["token"])
  end

  test "wrong password, wrong society and unknown user all give the same error" do
    [ { password: "nope" }, { code: "other" }, { username: "ghost" } ].each do |args|
      login(**args)
      assert_response :unauthorized
      assert_equal "unauthorized", response.parsed_body["error"]
    end
  end

  test "a switched-off society cannot sign in or keep using a session" do
    login
    headers = bearer
    @society.update!(active: false)
    get "/me", headers: headers
    assert_response :unauthorized
    login
    assert_response :unauthorized
  end

  test "logout ends the session" do
    login
    headers = bearer
    delete "/session", headers: headers
    assert_response :no_content
    get "/me", headers: headers
    assert_response :unauthorized
  end

  test "an idle session expires and a used one slides forward" do
    login
    headers = bearer
    travel 29.days do
      get "/me", headers: headers
      assert_response :success
    end
    travel 58.days do          # 29 days after the last use: still alive
      get "/me", headers: headers
      assert_response :success
    end
    travel 100.days do         # past the 90-day absolute limit
      get "/me", headers: headers
      assert_response :unauthorized
    end
  end

  test "changing the password signs out the other devices" do
    login
    first = bearer
    login
    second = bearer
    patch "/password", params: { current_password: @temp, password: "a-new-password", password_confirmation: "a-new-password" },
                       headers: second, as: :json
    assert_response :no_content
    get "/me", headers: first
    assert_response :unauthorized
    get "/me", headers: second
    assert_response :success
    assert_not response.parsed_body["user"]["must_change_password"]
  end

  test "username and society code are matched regardless of case" do
    login(code: " DEMO ", username: "ADMIN")
    assert_response :success
  end

  test "a username differing only in case is a duplicate" do
    duplicate = @society.users.new(username: "Admin", password: "another-pass", role: @user.role)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:username], "has already been taken"
  end

  test "a staff token cannot reach platform endpoints or end a platform session" do
    PlatformAdmin.create!(name: "Team", email: "team@example.com", password: "secret-pass-1")
    post "/platform/session", params: { email: "team@example.com", password: "secret-pass-1" }, as: :json
    platform_headers = bearer
    login
    staff_headers = bearer

    get "/platform/societies", headers: staff_headers
    assert_response :unauthorized
    get "/me", headers: platform_headers
    assert_response :unauthorized

    delete "/session", headers: platform_headers
    assert_response :unauthorized
    get "/platform/societies", headers: platform_headers
    assert_response :success
  end

  test "disabling a user ends their sessions" do
    login
    headers = bearer
    @user.update!(active: false)
    get "/me", headers: headers
    assert_response :unauthorized
  end
end
