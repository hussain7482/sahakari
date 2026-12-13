require "test_helper"

class SocietyOwnedTest < ActiveSupport::TestCase
  SIGN_IN_REQUEST = Struct.new(:remote_ip, :user_agent).new("127.0.0.1", "test")

  test "loading another society's record during a staff request raises" do
    other_society_user_id = users(:lakeview_admin).id
    act_as users(:sunrise_admin)

    assert_raises(SocietyOwned::CrossSocietyAccessError) { User.find(other_society_user_id) }
  end

  test "saving another society's record during a staff request raises" do
    other_society_role = roles(:lakeview_admin)
    act_as users(:sunrise_admin)

    assert_raises(SocietyOwned::CrossSocietyAccessError) { other_society_role.update!(name: "Hijacked") }
  end

  test "the current society's records load normally" do
    act_as users(:sunrise_admin)

    assert_equal "sunrise.cashier", User.find(users(:sunrise_cashier).id).username
  end

  test "records from any society load when no staff member is signed in" do
    assert_equal "lakeview.admin", User.find(users(:lakeview_admin).id).username
  end

  private
    def act_as(user)
      session, _token = Session.start!(user, SIGN_IN_REQUEST)
      Current.session = session
    end
end
