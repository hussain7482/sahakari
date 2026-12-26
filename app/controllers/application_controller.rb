class ApplicationController < ActionController::API
  include Authentication
  include PaginatedResponses

  rescue_from ActiveRecord::RecordInvalid do |e|
    render json: { error: "validation_failed", details: e.record.errors.to_hash }, status: :unprocessable_entity
  end
  rescue_from ActiveRecord::RecordNotDestroyed do |e|
    render json: { error: "cannot_delete", details: e.record.errors.to_hash }, status: :unprocessable_entity
  end
  rescue_from ActiveRecord::RecordNotFound do
    render json: { error: "not_found" }, status: :not_found
  end
  rescue_from ActionController::ParameterMissing do |e|
    render json: { error: "parameter_missing", details: e.message }, status: :bad_request
  end
end
