module Platform
  class SessionsController < BaseController
    include SessionEndpoints

    private
      def sign_in_with_credentials
        PlatformAdmin.sign_in(email: params.require(:email), password: params.require(:password))
      end

      def sign_in_details(admin)
        { admin: { id: admin.id, name: admin.name, email: admin.email } }
      end
  end
end
