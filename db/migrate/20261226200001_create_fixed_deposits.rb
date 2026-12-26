class CreateFixedDeposits < ActiveRecord::Migration[8.1]
  def change
    add_reference :vouchers, :source, polymorphic: true

    create_table :fixed_deposits do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :member, null: false, foreign_key: true
      t.string :deposit_number, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.decimal :annual_rate, precision: 5, scale: 2, null: false
      t.decimal :early_closure_rate_cut, precision: 5, scale: 2, null: false
      t.integer :period_months, null: false
      t.date :start_date, null: false
      t.date :maturity_date, null: false
      t.decimal :maturity_amount, precision: 18, scale: 2, null: false
      t.date :closed_on
      t.boolean :closed_early, null: false, default: false
      t.decimal :paid_interest, precision: 18, scale: 2
      t.decimal :paid_amount, precision: 18, scale: 2
      t.timestamps
      t.index %i[society_id deposit_number], unique: true
      t.index %i[society_id closed_on maturity_date]
      t.check_constraint "amount > 0", name: "fixed_deposits_amount_positive"
    end
  end
end
