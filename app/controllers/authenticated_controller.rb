class AuthenticatedController < ApplicationController
  include Pundit::Authorization

  before_action :require_password_change_done!
  after_action :verify_authorized
  after_action :verify_policy_scoped, if: -> { action_name == "index" }

  rescue_from Pundit::NotAuthorizedError do |error|
    render json: { error: "forbidden", action: error.query }, status: :forbidden
  end

  private
    def pundit_user = Current.user

    def require_password_change_done!
      return unless Current.user.must_change_password? && !password_change_exempt?
      render json: { error: "password_change_required" }, status: :forbidden
    end

    def password_change_exempt? = false
end
