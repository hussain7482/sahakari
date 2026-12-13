require "test_helper"

class PlatformSocietiesTest < ActionDispatch::IntegrationTest
  setup do
    @admin = PlatformAdmin.create!(name: "Team", email: "team@example.com", password: "secret-pass-1")
  end

  def auth
    post "/platform/session", params: { email: "team@example.com", password: "secret-pass-1" }, as: :json
    { "Authorization" => "Bearer #{response.parsed_body['token']}" }
  end

  def payload(code: "demo")
    { society: { name: "Demo Sangha", code: code, books_start_date: "2026-04-01" }, admin_username: "admin" }
  end

  test "rejects requests without a token" do
    post "/platform/societies", params: payload, as: :json
    assert_response :unauthorized
  end

  test "creates a society with ledgers, sequences, roles and a first admin" do
    post "/platform/societies", params: payload, headers: auth, as: :json
    assert_response :created

    society = Society.find_by!(code: "demo")
    assert_equal Ledger::BUILT_IN.size, society.ledgers.count
    assert_equal NumberSequence::PREFIXES.sort, society.number_sequences.pluck(:prefix).sort
    assert_equal %w[Accountant Admin Cashier Viewer], society.roles.pluck(:name).sort
    assert_equal "Admin", society.users.sole.role.name
    assert society.users.sole.must_change_password
    assert response.parsed_body["temporary_password"].present?
    assert_nil response.parsed_body["admin"]["password_digest"]
  end

  test "a failed society creation leaves nothing behind" do
    Society.create!(name: "Existing", code: "demo", books_start_date: "2026-04-01")
    assert_no_difference [ "Ledger.count", "Role.count", "User.count" ] do
      post "/platform/societies", params: payload, headers: auth, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "a society can be switched off" do
    post "/platform/societies", params: payload, headers: auth, as: :json
    id = response.parsed_body["society"]["id"]
    patch "/platform/societies/#{id}", params: { society: { active: false } }, headers: auth, as: :json
    assert_response :success
    assert_not Society.find(id).active
  end
end
