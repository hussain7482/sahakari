class Role < ApplicationRecord
  belongs_to :society
  has_many :users, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :society_id }
  validate :permissions_are_known

  def can?(key) = permissions.include?(key.to_s)

  # Copies the starter roles into a new society and returns them by name.
  def self.seed_defaults_for!(society)
    Permissions::STARTER_ROLES.to_h do |name, keys|
      [ name, society.roles.create!(name: name, permissions: keys, system: name == "Admin") ]
    end
  end

  private

  def permissions_are_known
    unknown = permissions - Permissions::ALL
    errors.add(:permissions, "contains unknown keys: #{unknown.join(', ')}") if unknown.any?
  end
end
