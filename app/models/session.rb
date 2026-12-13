class Session < ApplicationRecord
  belongs_to :authenticatable, polymorphic: true

  IDLE_LIMIT     = { "User" => 30.days, "PlatformAdmin" => 8.hours }.freeze
  ABSOLUTE_LIMIT = { "User" => 90.days, "PlatformAdmin" => 7.days }.freeze
  TOUCH_EVERY    = 5.minutes

  scope :expired, -> { where("expires_at < :now", now: Time.current) }

  def self.start!(account, request)
    raw_token = SecureRandom.urlsafe_base64(32)
    now = Time.current
    session = create!(
      authenticatable: account,
      token_digest: digest(raw_token),
      ip_address: request.remote_ip,
      user_agent: request.user_agent.to_s.first(255),
      last_used_at: now,
      expires_at: now + ABSOLUTE_LIMIT.fetch(account.class.name)
    )
    [ session, raw_token ]
  end

  def self.resume(raw_token, account_class)
    session = authenticate(raw_token)
    session if session&.authenticatable_type == account_class.name && session.authenticatable.allowed_to_sign_in?
  end

  def self.authenticate(raw_token)
    return if raw_token.blank?
    session = find_by(token_digest: digest(raw_token))
    return unless session
    if session.expired?
      session.destroy
      return
    end
    session.update_column(:last_used_at, Time.current) if session.last_used_at < TOUCH_EVERY.ago
    session
  end

  def self.digest(raw_token) = OpenSSL::Digest::SHA256.hexdigest(raw_token)

  def self.purge_expired!
    expired.delete_all
    IDLE_LIMIT.each { |type, limit| where(authenticatable_type: type).where("last_used_at < ?", limit.ago).delete_all }
  end

  def expired?
    now = Time.current
    now > expires_at || now > last_used_at + IDLE_LIMIT.fetch(authenticatable_type)
  end
end
