class UsersController < AuthenticatedController
  before_action :set_user, only: %i[show update]

  def index
    authorize User
    render_paginated(policy_scope(User).includes(:role).order(:username)) { |user| user_json(user) }
  end

  def show
    render json: user_json(@user)
  end

  def create
    authorize User
    user, temporary_password = Current.society.users.create_with_temporary_password!(
      username: params.require(:user).require(:username),
      name: params.dig(:user, :name).presence,
      role: society_role(params.require(:user).require(:role_id))
    )
    render json: { user: user_json(user), temporary_password: temporary_password }, status: :created
  end

  def update
    @user.update!(user_params)
    render json: user_json(@user)
  end

  private
    def set_user
      @user = authorize policy_scope(User).find(params[:id])
    end

    def user_params
      attributes = params.require(:user).permit(:name, :active, :role_id).to_h
      attributes[:role] = society_role(attributes.delete("role_id")) if attributes.key?("role_id")
      attributes
    end

    def society_role(role_id)
      policy_scope(Role).find(role_id)
    end

    def user_json(user)
      user.as_json(only: %i[id name username active must_change_password last_sign_in_at])
          .merge(role: user.role.as_json(only: %i[id name]))
    end
end
