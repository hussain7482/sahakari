class MemberPolicy < ApplicationPolicy
  PROFILE_ATTRIBUTES = %i[
    full_name guardian_name date_of_birth gender phone email address pincode
    nominee_name nominee_relation joined_on
    membership_type marital_status alternate_phone occupation income_range village taluk district state
    bank_name bank_ifsc nominee_date_of_birth nominee_phone nominee_guardian_name
  ].freeze
  KYC_ATTRIBUTES = %i[aadhaar_number pan_number voter_id_number ration_card_number bank_account_number].freeze

  def index? = true
  def show? = true
  def create? = user.can?("members.create")
  def update? = user.can?("members.edit")
  def view_kyc? = user.can?("members.view_kyc")

  def permitted_attributes
    view_kyc? ? PROFILE_ATTRIBUTES + KYC_ATTRIBUTES : PROFILE_ATTRIBUTES
  end
end
