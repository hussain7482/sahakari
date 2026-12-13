module SessionTestHelper
  FIXTURE_PASSWORD = "password123"

  def staff_headers_for(user)
    post "/session", params: { society_code: user.society.code, username: user.username, password: FIXTURE_PASSWORD }, as: :json
    { "Authorization" => "Bearer #{response.parsed_body.fetch('token')}" }
  end
end
