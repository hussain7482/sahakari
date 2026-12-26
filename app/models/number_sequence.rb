class NumberSequence < ApplicationRecord
  include SocietyOwned
  PREFIXES = %w[M FD RD LN V L MV LA].freeze

  validates :prefix, inclusion: { in: PREFIXES }, uniqueness: { scope: :society_id }

  # Next number for a society, e.g. "FD-0006". The row lock stops two employees
  # saving at the same moment from getting the same number.
  def self.next_number!(society, prefix)
    transaction do
      seq = where(society_id: society.id, prefix: prefix).lock.first!
      seq.update!(last_value: seq.last_value + 1)
      format("%s-%04d", prefix, seq.last_value)
    end
  end
end
