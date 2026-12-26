class User < ApplicationRecord
  include SocietyOwned

  TEMPORARY_PASSWORD_LENGTH = 12

  belongs_to :role
  has_many :sessions, as: :authenticatable, dependent: :delete_all
  has_secure_password

  normalizes :username, with: ->(username) { username.to_s.strip.downcase }

  validates :username, presence: true, uniqueness: { scope: :society_id },
                       format: { with: /\A[a-z0-9._-]{3,40}\z/ }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validate :role_belongs_to_same_society
  validate :role_grantable_by_current_user, if: -> { Current.user && will_save_change_to_role_id? }
  validate :current_user_keeps_own_access, on: :update, if: -> { Current.user == self }

  after_update -> { sessions.delete_all }, if: -> { saved_change_to_active? && !active? }

  delegate :can?, to: :role

  scope :active_admins, -> { where(active: true, role: Role.where(system: true)) }

  def self.sign_in(society_code:, username:, password:)
    society = Society.find_by(code: society_code, active: true)
    user = authenticate_by(society: society, username: username, password: password, active: true)
    user&.update_column(:last_sign_in_at, Time.current)
    user
  end

  def self.create_with_temporary_password!(**attributes)
    temporary_password = generate_temporary_password
    user = create!(**attributes, password: temporary_password, must_change_password: true)
    [ user, temporary_password ]
  end

  def self.generate_temporary_password = SecureRandom.alphanumeric(TEMPORARY_PASSWORD_LENGTH)

  def allowed_to_sign_in? = active? && society.active?

  def reset_password!
    temporary_password = self.class.generate_temporary_password
    transaction do
      update!(password: temporary_password, must_change_password: true)
      sessions.delete_all
    end
    temporary_password
  end

  private
    def role_belongs_to_same_society
      errors.add(:role, "must belong to the same society") if role && role.society_id != society_id
    end

    def role_grantable_by_current_user
      errors.add(:role, "has permissions you do not have") if role && !role.grantable_by?(Current.user)
    end

    def current_user_keeps_own_access
      errors.add(:active, "cannot be switched off for your own account") if will_save_change_to_active? && !active?
      errors.add(:role, "cannot be changed for your own account") if will_save_change_to_role_id?
    end
end
