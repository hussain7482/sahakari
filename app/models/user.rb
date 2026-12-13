class User < ApplicationRecord
  belongs_to :society
  belongs_to :role
  has_many :sessions, as: :authenticatable, dependent: :delete_all
  has_secure_password

  normalizes :username, with: ->(username) { username.to_s.strip.downcase }

  validates :username, presence: true, uniqueness: { scope: :society_id },
                       format: { with: /\A[a-z0-9._-]{3,40}\z/ }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validate :role_belongs_to_same_society

  after_update -> { sessions.delete_all }, if: -> { saved_change_to_active? && !active? }

  delegate :can?, to: :role

  def self.sign_in(society_code:, username:, password:)
    society = Society.find_by(code: society_code, active: true)
    user = authenticate_by(society: society, username: username, password: password, active: true)
    user&.update_column(:last_sign_in_at, Time.current)
    user
  end

  def allowed_to_sign_in? = active? && society.active?

  private
    def role_belongs_to_same_society
      errors.add(:role, "must belong to the same society") if role && role.society_id != society_id
    end
end
