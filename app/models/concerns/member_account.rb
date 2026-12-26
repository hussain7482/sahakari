module MemberAccount
  extend ActiveSupport::Concern

  included do
    include SocietyOwned

    belongs_to :member
    has_many :vouchers, as: :source, dependent: :restrict_with_error

    validates :start_date, presence: true
    validate :start_date_within_books, on: :create
    validate :member_is_active, on: :create
  end

  private
    def post_voucher!(created_by, date, narration, entries)
      Voucher.post!(society: society, created_by: created_by, voucher_date: date, narration: narration, entries: entries, source: self)
    end

    def start_date_within_books
      problem = start_date && society.books_date_problem(start_date)
      errors.add(:start_date, problem) if problem
    end

    def member_is_active
      errors.add(:member, "is not an active member") unless member&.active?
    end

    def raise_if_errors!
      raise ActiveRecord::RecordInvalid, self if errors.any?
    end
end
