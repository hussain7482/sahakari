class RateSlab < ApplicationRecord
  include SocietyOwned
  enum :deposit_type, { fixed: "fixed", recurring: "recurring" }

  validates :period_months, numericality: { only_integer: true, greater_than: 0 },
                            uniqueness: { scope: [ :society_id, :deposit_type ] }
  validates :annual_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
end
