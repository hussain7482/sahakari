require "test_helper"

class UsersTest < ActionDispatch::IntegrationTest
  setup do
    @admin_headers = staff_headers_for(users(:sunrise_admin))
  end

  test "lists only the current society's staff" do
    get "/users", headers: @admin_headers

    assert_response :success
    usernames = response.parsed_body["data"].pluck("username")
    assert_includes usernames, "sunrise.cashier"
    assert_not_includes usernames, "lakeview.admin"
  end

  test "creates a staff member with a temporary password they must change" do
    post "/users", params: { user: { username: "New.Cashier", role_id: roles(:sunrise_cashier).id } },
                   headers: @admin_headers, as: :json

    assert_response :created
    created = societies(:sunrise).users.find_by!(username: "new.cashier")
    assert created.must_change_password
    assert created.authenticate(response.parsed_body.fetch("temporary_password"))
    assert_equal "Cashier", response.parsed_body.dig("user", "role", "name")
  end

  test "the same username can exist in two societies" do
    post "/users", params: { user: { username: "lakeview.admin", role_id: roles(:sunrise_cashier).id } },
                   headers: @admin_headers, as: :json

    assert_response :created
  end

  test "another society's staff and roles are not found" do
    get "/users/#{users(:lakeview_admin).id}", headers: @admin_headers
    assert_response :not_found

    patch "/users/#{users(:lakeview_admin).id}", params: { user: { active: false } }, headers: @admin_headers, as: :json
    assert_response :not_found
    assert users(:lakeview_admin).reload.active

    post "/users", params: { user: { username: "sneaky", role_id: roles(:lakeview_admin).id } },
                   headers: @admin_headers, as: :json
    assert_response :not_found

    post "/users/#{users(:lakeview_admin).id}/password_reset", headers: @admin_headers
    assert_response :not_found
  end

  test "staff without users.manage are forbidden" do
    cashier_headers = staff_headers_for(users(:sunrise_cashier))

    get "/users", headers: cashier_headers

    assert_response :forbidden
    assert_equal "index?", response.parsed_body["action"]
  end

  test "switching a staff member off ends their sessions" do
    cashier_headers = staff_headers_for(users(:sunrise_cashier))

    patch "/users/#{users(:sunrise_cashier).id}", params: { user: { active: false } }, headers: @admin_headers, as: :json

    assert_response :success
    get "/me", headers: cashier_headers
    assert_response :unauthorized
  end

  test "an admin cannot switch off or change the role of their own account" do
    own_id = users(:sunrise_admin).id

    patch "/users/#{own_id}", params: { user: { active: false } }, headers: @admin_headers, as: :json
    assert_response :unprocessable_entity

    patch "/users/#{own_id}", params: { user: { role_id: roles(:sunrise_cashier).id } }, headers: @admin_headers, as: :json
    assert_response :unprocessable_entity
  end

  test "a staff manager cannot hand out permissions they do not have" do
    manager_headers = staff_headers_for(users(:sunrise_staff_manager))

    post "/users", params: { user: { username: "new.admin", role_id: roles(:sunrise_admin).id } },
                   headers: manager_headers, as: :json
    assert_response :unprocessable_entity

    patch "/users/#{users(:sunrise_cashier).id}", params: { user: { role_id: roles(:sunrise_admin).id } },
                                                  headers: manager_headers, as: :json
    assert_response :unprocessable_entity
  end

  test "resetting a password gives a new temporary password and signs the user out" do
    cashier_headers = staff_headers_for(users(:sunrise_cashier))

    post "/users/#{users(:sunrise_cashier).id}/password_reset", headers: @admin_headers

    assert_response :created
    cashier = users(:sunrise_cashier).reload
    assert cashier.must_change_password
    assert cashier.authenticate(response.parsed_body.fetch("temporary_password"))
    get "/me", headers: cashier_headers
    assert_response :unauthorized
  end

  test "roles list shows only the current society's roles" do
    get "/roles", headers: @admin_headers

    assert_response :success
    assert_equal [ roles(:sunrise_admin), roles(:sunrise_cashier), roles(:sunrise_staff_manager) ].map(&:id).sort,
                 response.parsed_body["data"].pluck("id").sort
  end
end
