class AuthenticatedController < ApplicationController
  before_action :require_password_change_done!

  private
    def require_password_change_done!
      return unless Current.user.must_change_password? && !password_change_exempt?
      render json: { error: "password_change_required" }, status: :forbidden
    end

    def password_change_exempt? = false

    def require_permission!(key)
      render json: { error: "forbidden", permission: key }, status: :forbidden unless Current.user.can?(key)
    end
end
