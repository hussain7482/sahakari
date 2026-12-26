class CreateVouchers < ActiveRecord::Migration[8.1]
  def change
    create_table :vouchers do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.references :reversal_of, foreign_key: { to_table: :vouchers }, index: { unique: true }
      t.string :voucher_number, null: false
      t.string :kind, null: false
      t.date :voucher_date, null: false
      t.string :narration, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.timestamps
      t.index %i[society_id voucher_number], unique: true
      t.index %i[society_id voucher_date id]
      t.check_constraint "amount > 0", name: "vouchers_amount_positive"
    end

    create_table :voucher_entries do |t|
      t.references :society, null: false, foreign_key: true
      t.references :voucher, null: false, foreign_key: true
      t.references :ledger, null: false, foreign_key: true
      t.decimal :debit, precision: 14, scale: 2, null: false, default: 0
      t.decimal :credit, precision: 14, scale: 2, null: false, default: 0
      t.timestamps
      t.check_constraint "(debit > 0 AND credit = 0) OR (credit > 0 AND debit = 0)", name: "voucher_entries_one_sided"
    end
  end
end
