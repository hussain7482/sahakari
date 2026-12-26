class CreateRecurringDeposits < ActiveRecord::Migration[8.1]
  def change
    create_table :recurring_deposits do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :member, null: false, foreign_key: true
      t.string :deposit_number, null: false
      t.decimal :monthly_amount, precision: 14, scale: 2, null: false
      t.decimal :annual_rate, precision: 5, scale: 2, null: false
      t.decimal :early_closure_rate_cut, precision: 5, scale: 2, null: false
      t.integer :period_months, null: false
      t.integer :paid_count, null: false, default: 0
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
      t.check_constraint "monthly_amount > 0", name: "recurring_deposits_amount_positive"
      t.check_constraint "paid_count BETWEEN 0 AND period_months", name: "recurring_deposits_paid_count_in_period"
    end

    create_table :recurring_deposit_installments do |t|
      t.references :society, null: false, foreign_key: true
      t.references :recurring_deposit, null: false, foreign_key: true, index: false
      t.references :voucher, null: false, foreign_key: true
      t.integer :number, null: false
      t.date :paid_on, null: false
      t.timestamps
      t.index %i[recurring_deposit_id number], unique: true, name: "index_rd_installments_on_deposit_and_number"
    end
  end
end
