require "test_helper"

class RolePolicyTest < ActiveSupport::TestCase
  test "staff who manage users can list roles" do
    assert RolePolicy.new(users(:sunrise_staff_manager), Role).index?
  end

  test "staff without users.manage or roles.manage cannot list roles" do
    assert_not RolePolicy.new(users(:sunrise_cashier), Role).index?
  end

  test "the scope only includes the signed-in user's society" do
    resolved = RolePolicy::Scope.new(users(:sunrise_admin), Role).resolve

    assert_includes resolved, roles(:sunrise_cashier)
    assert_not_includes resolved, roles(:lakeview_admin)
  end
end
