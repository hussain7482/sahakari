module SocietyOwned
  extend ActiveSupport::Concern

  class CrossSocietyAccessError < StandardError; end

  included do
    belongs_to :society

    after_find :ensure_belongs_to_current_society
    before_save :ensure_belongs_to_current_society
  end

  private
    def ensure_belongs_to_current_society
      current_society_id = Current.society&.id
      return if current_society_id.nil? || !has_attribute?(:society_id) || society_id == current_society_id

      raise CrossSocietyAccessError,
            "#{self.class.name} #{id.inspect} belongs to society #{society_id}, not the current society #{current_society_id}"
    end
end
