class SocietySearch
  HITS_PER_KIND = 5

  Hit = Data.define(:kind, :record, :title, :subtitle, :matched_on)

  def initialize(society, query, full_kyc: false)
    @society = society
    @query = query.to_s.strip
    @full_kyc = full_kyc
  end

  def hits
    return [] if @query.blank?
    member_hits + deposit_hits(:fd, @society.fixed_deposits) + deposit_hits(:rd, @society.recurring_deposits) + ledger_hits
  end

  private
    def member_hits
      @society.members.search(@query, full_kyc: @full_kyc).order(:full_name, :id).limit(HITS_PER_KIND).map do |member|
        Hit.new(kind: :member, record: member, title: member.full_name, matched_on: member.matched_on(@query),
                subtitle: [ member.member_number, member.village.presence ].compact.join(" · "))
      end
    end

    def deposit_hits(kind, deposits)
      matching(deposits, :deposit_number).includes(:member).order(:id).limit(HITS_PER_KIND).map do |deposit|
        Hit.new(kind: kind, record: deposit, title: deposit.deposit_number, subtitle: deposit.member.full_name, matched_on: nil)
      end
    end

    def ledger_hits
      matching(@society.ledgers, :name).order(:name, :id).limit(HITS_PER_KIND).map do |ledger|
        Hit.new(kind: :ledger, record: ledger, title: ledger.name, subtitle: ledger.ledger_type.capitalize, matched_on: nil)
      end
    end

    def matching(records, column)
      records.where(records.arel_table[column].matches("%#{ApplicationRecord.sanitize_sql_like(@query)}%"))
    end
end
