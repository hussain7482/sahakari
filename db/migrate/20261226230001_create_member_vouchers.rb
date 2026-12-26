class CreateMemberVouchers < ActiveRecord::Migration[8.1]
  def change
    create_table :member_vouchers do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :member, null: false, foreign_key: true
      t.references :account_ledger, null: false, foreign_key: { to_table: :ledgers }
      t.references :pay_ledger, null: false, foreign_key: { to_table: :ledgers }
      t.references :posted_voucher, foreign_key: { to_table: :vouchers }
      t.string :voucher_number, null: false
      t.string :voucher_type, null: false
      t.string :status, null: false, default: "pending"
      t.date :voucher_date, null: false
      t.date :paid_on
      t.string :account_number
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.jsonb :notes, null: false, default: {}
      t.string :cheque_number
      t.string :narration
      t.timestamps
      t.index %i[society_id voucher_number], unique: true
      t.index %i[society_id voucher_date]
      t.index %i[society_id paid_on]
      t.check_constraint "amount > 0", name: "member_vouchers_amount_positive"
    end
  end
end
