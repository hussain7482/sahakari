class MeController < AuthenticatedController
  def password_change_exempt? = true

  def show
    skip_authorization
    user, society = Current.user, Current.society
    render json: {
      user: { id: user.id, name: user.name, username: user.username, must_change_password: user.must_change_password? },
      role: { name: user.role.name, permissions: user.role.permissions },
      society: { id: society.id, name: society.name, code: society.code }
    }
  end
end
