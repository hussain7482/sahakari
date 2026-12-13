class PasswordsController < AuthenticatedController
  def password_change_exempt? = true

  def update
    skip_authorization
    user = Current.user
    unless user.authenticate(params.require(:current_password))
      return render json: { error: "wrong_current_password" }, status: :unprocessable_entity
    end

    user.update!(password: params.require(:password), password_confirmation: params.require(:password_confirmation),
                 must_change_password: false)
    user.sessions.where.not(id: Current.session.id).delete_all   # sign out every other device
    head :no_content
  end
end
