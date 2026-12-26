class SocietyPolicy < ApplicationPolicy
  def show? = own_society?
  def update? = own_society? && user.can?("rates.manage")

  private
    def own_society? = record.id == user.society_id
end
