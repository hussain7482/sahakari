class RolesController < AuthenticatedController
  def index
    authorize Role
    render_paginated(policy_scope(Role).order(:name)) { |role| role.as_json(only: %i[id name permissions system]) }
  end
end
