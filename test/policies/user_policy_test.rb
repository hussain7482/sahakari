require "test_helper"

class UserPolicyTest < ActiveSupport::TestCase
  test "staff with users.manage can manage staff" do
    policy = UserPolicy.new(users(:sunrise_staff_manager), users(:sunrise_cashier))

    assert policy.index?
    assert policy.create?
    assert policy.update?
    assert policy.reset_password?
  end

  test "staff without users.manage cannot manage staff" do
    policy = UserPolicy.new(users(:sunrise_cashier), users(:sunrise_admin))

    assert_not policy.index?
    assert_not policy.create?
    assert_not policy.update?
    assert_not policy.reset_password?
  end

  test "nothing can be destroyed" do
    assert_not UserPolicy.new(users(:sunrise_admin), users(:sunrise_cashier)).destroy?
  end

  test "the scope only includes the signed-in user's society" do
    resolved = UserPolicy::Scope.new(users(:sunrise_admin), User).resolve

    assert_includes resolved, users(:sunrise_cashier)
    assert_not_includes resolved, users(:lakeview_admin)
  end
end
