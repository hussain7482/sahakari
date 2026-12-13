class SessionsController < ApplicationController
  include SessionEndpoints

  private
    def sign_in_with_credentials
      User.sign_in(
        society_code: params.require(:society_code),
        username: params.require(:username),
        password: params.require(:password)
      )
    end

    def sign_in_details(user)
      { expires_in_idle_days: Session::IDLE_LIMIT.fetch("User").in_days.to_i,
        must_change_password: user.must_change_password? }
    end
end
