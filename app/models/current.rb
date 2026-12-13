class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :authenticatable, to: :session, allow_nil: true

  def user
    authenticatable if authenticatable.is_a?(User)
  end

  def platform_admin
    authenticatable if authenticatable.is_a?(PlatformAdmin)
  end

  def society
    user&.society
  end
end
