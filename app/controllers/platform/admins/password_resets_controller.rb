module Platform
  module Admins
    class PasswordResetsController < BaseController
      def create
        admin = Society.find(params[:society_id]).users.active_admins.find(params[:admin_id])
        render json: { temporary_password: admin.reset_password! }, status: :created
      end
    end
  end
end
