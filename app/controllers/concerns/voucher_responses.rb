module VoucherResponses
  private
    def voucher_json(voucher)
      voucher.as_json(only: %i[id voucher_number kind voucher_date narration amount reversal_of_id source_type source_id created_at]).merge(
        reversed_by_id: voucher.reversal&.id,
        created_by: voucher.created_by.as_json(only: %i[id username]),
        entries: voucher.entries.map { |entry| voucher_entry_json(entry) }
      )
    end

    def voucher_entry_json(entry)
      entry.as_json(only: %i[debit credit]).merge(ledger: entry.ledger.as_json(only: %i[id code name]))
    end
end
