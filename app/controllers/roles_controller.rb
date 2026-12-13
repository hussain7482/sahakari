class RolesController < AuthenticatedController
  def index
    authorize Role
    render json: policy_scope(Role).order(:name).as_json(only: %i[id name permissions system])
  end
end
