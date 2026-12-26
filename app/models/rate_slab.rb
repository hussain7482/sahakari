class RateSlab < ApplicationRecord
  include SocietyOwned
  enum :deposit_type, { fixed: "fixed", recurring: "recurring" }

  validates :period_months, numericality: { only_integer: true, greater_than: 0 },
                            uniqueness: { scope: [ :society_id, :deposit_type ] }
  validates :annual_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }

  def self.rate_for(society, deposit_type, months)
    slabs = where(society: society, deposit_type: deposit_type).order(:period_months)
    (slabs.select { |slab| slab.period_months <= months.to_i }.last || slabs.first)&.annual_rate
  end
end
