class MembersController < AuthenticatedController
  include MoneyLedgerParam

  before_action :set_member, only: %i[show update]

  def index
    authorize Member
    members = policy_scope(Member).order(:member_number)
    members = members.search(params[:q], full_kyc: policy(Member).view_kyc?) if params[:q].present?
    render_paginated(members) { |member| member_json(member).merge(matched_on: member.matched_on(params[:q])) }
  end

  def show
    render json: member_json(@member).merge(
      savings: { share_money: @member.share_money, savings_account: @member.savings_balance,
                 fixed_deposits: @member.fixed_deposits.running.sum(:amount),
                 recurring_deposits: @member.recurring_deposits.saved_amount },
      loans_outstanding: @member.loans.running.sum(:outstanding)
    )
  end

  def create
    member = authorize Current.society.members.new
    authorize_kyc_changes(member)
    member.assign_attributes(permitted_attributes(member))
    params[:joining].present? ? join_with_money(member) : member.save!
    render json: member_json(member), status: :created
  end

  def update
    authorize_kyc_changes(@member)
    @member.update!(permitted_attributes(@member))
    render json: member_json(@member)
  end

  private
    def join_with_money(member)
      joining = params.expect(joining: %i[share_money admission_fee pay_ledger_id])
      member.join!(share_money: joining.fetch(:share_money, 0), admission_fee: joining.fetch(:admission_fee, 0),
                   pay_ledger: money_ledger(joining[:pay_ledger_id]), received_by: Current.user)
    end

    def set_member
      @member = authorize policy_scope(Member).find(params[:id])
    end

    def authorize_kyc_changes(member)
      authorize member, :view_kyc? if params.require(:member).keys.intersect?(MemberPolicy::KYC_ATTRIBUTES.map(&:to_s))
    end

    def member_json(member)
      member.as_json(except: [ :society_id, :aadhaar_last_four, *MemberPolicy::KYC_ATTRIBUTES ]).merge(kyc_json(member))
    end

    def kyc_json(member)
      return MemberPolicy::KYC_ATTRIBUTES.index_with { |attribute| member.public_send(attribute) } if policy(member).view_kyc?

      MemberPolicy::KYC_ATTRIBUTES.index_with { |attribute| member.masked_kyc(attribute) }
                                  .merge(aadhaar_number: member.masked_aadhaar_number)
    end
end
