module DateParams
  extend ActiveSupport::Concern

  included do
    rescue_from Date::Error do
      render json: { error: "invalid_date", details: "Dates must look like 2026-04-01" }, status: :bad_request
    end
  end

  private
    def date_param(name)
      Date.iso8601(params[name].to_s) if params[name].present?
    end
end
