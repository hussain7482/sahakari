module Platform
  class AdminsController < BaseController
    ADMIN_FIELDS = %i[id name username must_change_password last_sign_in_at].freeze

    def index
      admins = Society.find(params[:society_id]).users.active_admins.order(:username)
      render_paginated(admins) { |admin| admin.as_json(only: ADMIN_FIELDS) }
    end
  end
end
