module SessionEndpoints
  extend ActiveSupport::Concern

  SIGN_IN_ATTEMPTS = 10
  SIGN_IN_WINDOW = 3.minutes

  included do
    allow_unauthenticated_access only: :create
    rate_limit to: SIGN_IN_ATTEMPTS, within: SIGN_IN_WINDOW, only: :create,
               with: -> { render json: { error: "too_many_attempts" }, status: :too_many_requests }
  end

  def create
    account = sign_in_with_credentials
    return request_authentication unless account

    _session, token = start_new_session_for(account)
    render json: { token: token, **sign_in_details(account) }
  end

  def destroy
    terminate_session
    head :no_content
  end
end
