module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def require_authentication
      resume_session || request_authentication
    end

    def resume_session
      Current.session ||= Session.resume(bearer_token, authenticatable_class)
    end

    def bearer_token
      request.authorization.to_s[/\ABearer (.+)\z/, 1]
    end

    def authenticatable_class = User

    def request_authentication
      render json: { error: "unauthorized" }, status: :unauthorized
    end

    def start_new_session_for(account)
      Session.start!(account, request).tap { |new_session, _token| Current.session = new_session }
    end

    def terminate_session
      Current.session.destroy
    end
end
