class LinkVouchersToMembersAndAddSavingsLedger < ActiveRecord::Migration[8.1]
  def up
    add_reference :vouchers, :member, foreign_key: true
    execute "UPDATE vouchers SET member_id = source_id WHERE source_type = 'Member'"
    { "FixedDeposit" => "fixed_deposits", "RecurringDeposit" => "recurring_deposits", "Loan" => "loans" }.each do |type, table|
      execute <<~SQL
        UPDATE vouchers SET member_id = #{table}.member_id FROM #{table}
        WHERE vouchers.source_type = '#{type}' AND vouchers.source_id = #{table}.id
      SQL
    end

    execute <<~SQL
      INSERT INTO ledgers (society_id, code, name, ledger_type, system_locked, manual_entry_allowed, created_at, updated_at)
      SELECT id, 'L-savings', 'Members'' Savings Accounts', 'liability', TRUE, FALSE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM societies
      ON CONFLICT (society_id, code) DO NOTHING
    SQL
    execute <<~SQL
      INSERT INTO number_sequences (society_id, prefix, last_value, created_at, updated_at)
      SELECT societies.id, prefixes.prefix, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM societies CROSS JOIN (VALUES ('MV'), ('LA')) AS prefixes(prefix)
      ON CONFLICT (society_id, prefix) DO NOTHING
    SQL
  end

  def down
    execute "DELETE FROM number_sequences WHERE prefix IN ('MV', 'LA')"
    execute "DELETE FROM ledgers WHERE code = 'L-savings'"
    remove_reference :vouchers, :member
  end
end
