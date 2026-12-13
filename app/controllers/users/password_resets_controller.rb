module Users
  class PasswordResetsController < AuthenticatedController
    def create
      user = authorize policy_scope(User).find(params[:user_id]), :reset_password?
      render json: { temporary_password: user.reset_password! }, status: :created
    end
  end
end
