class PlatformAdmin < ApplicationRecord
  has_many :sessions, as: :authenticatable, dependent: :delete_all
  has_secure_password

  normalizes :email, with: ->(email) { email.to_s.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true

  after_update -> { sessions.delete_all }, if: -> { saved_change_to_active? && !active? }

  def self.sign_in(email:, password:)
    authenticate_by(email: email, password: password, active: true)
  end

  def allowed_to_sign_in? = active?
end
