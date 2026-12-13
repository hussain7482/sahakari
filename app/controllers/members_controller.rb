class MembersController < AuthenticatedController
  before_action :set_member, only: %i[show update]

  def index
    authorize Member
    members = policy_scope(Member).order(:member_number)
    members = members.search(params[:q]) if params[:q].present?
    render_paginated(members) { |member| member_json(member) }
  end

  def show
    render json: member_json(@member)
  end

  def create
    member = authorize Current.society.members.new
    authorize_kyc_changes(member)
    member.update!(permitted_attributes(member))
    render json: member_json(member), status: :created
  end

  def update
    authorize_kyc_changes(@member)
    @member.update!(permitted_attributes(@member))
    render json: member_json(@member)
  end

  private
    def set_member
      @member = authorize policy_scope(Member).find(params[:id])
    end

    def authorize_kyc_changes(member)
      authorize member, :view_kyc? if params.require(:member).keys.intersect?(MemberPolicy::KYC_ATTRIBUTES.map(&:to_s))
    end

    def member_json(member)
      show_kyc = policy(member).view_kyc?
      member.as_json(except: %i[society_id aadhaar_number pan_number]).merge(
        aadhaar_number: show_kyc ? member.aadhaar_number : member.masked_aadhaar_number,
        pan_number: show_kyc ? member.pan_number : member.masked_pan_number
      )
    end
end
