class MemberPolicy < ApplicationPolicy
  PROFILE_ATTRIBUTES = %i[
    full_name guardian_name date_of_birth gender phone email address pincode
    nominee_name nominee_relation joined_on
  ].freeze
  KYC_ATTRIBUTES = %i[aadhaar_number pan_number].freeze

  def index? = true
  def show? = true
  def create? = user.can?("members.create")
  def update? = user.can?("members.edit")
  def view_kyc? = user.can?("members.view_kyc")

  def permitted_attributes
    view_kyc? ? PROFILE_ATTRIBUTES + KYC_ATTRIBUTES : PROFILE_ATTRIBUTES
  end
end
