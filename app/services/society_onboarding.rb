# Creates a society and everything it needs, in one transaction, so a society
# is never left half set up. Returns the society, its first admin and the
# temporary password (shown once, never stored in plain text).
class SocietyOnboarding
  Result = Struct.new(:society, :admin, :temporary_password, keyword_init: true)

  DEFAULT_RATE_SLABS = [
    [ "fixed", 12, 7.5 ],
    [ "recurring", 12, 6.5 ]
  ].freeze

  def initialize(society_params:, admin_username:, opening_balances: {})
    @society_params = society_params
    @admin_username = admin_username
    @opening_balances = opening_balances
  end

  def call
    password = SecureRandom.alphanumeric(12)

    ActiveRecord::Base.transaction do
      society = Society.create!(@society_params)
      Ledger.seed_defaults_for!(society, @opening_balances)
      NumberSequence::PREFIXES.each { |p| society.number_sequences.create!(prefix: p, last_value: 0) }
      DEFAULT_RATE_SLABS.each do |type, months, rate|
        society.rate_slabs.create!(deposit_type: type, period_months: months, annual_rate: rate)
      end
      roles = Role.seed_defaults_for!(society)
      admin = society.users.create!(
        username: @admin_username, password: password,
        role: roles.fetch("Admin"), must_change_password: true
      )
      Result.new(society: society, admin: admin, temporary_password: password)
    end
  end
end
