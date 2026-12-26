class CreateLoans < ActiveRecord::Migration[8.1]
  def change
    create_table :loans do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :member, null: false, foreign_key: true
      t.references :fixed_deposit, foreign_key: true, index: { unique: true, where: "closed_on IS NULL" }
      t.string :loan_number, null: false
      t.string :loan_type, null: false
      t.decimal :principal, precision: 14, scale: 2, null: false
      t.decimal :annual_rate, precision: 5, scale: 2, null: false
      t.integer :period_months, null: false
      t.decimal :emi, precision: 14, scale: 2, null: false
      t.date :start_date, null: false
      t.date :end_date, null: false
      t.decimal :outstanding, precision: 14, scale: 2, null: false
      t.decimal :unpaid_interest, precision: 14, scale: 2, null: false, default: 0
      t.decimal :total_repaid, precision: 18, scale: 2, null: false, default: 0
      t.date :interest_paid_until, null: false
      t.date :closed_on
      t.timestamps
      t.index %i[society_id loan_number], unique: true
      t.index %i[society_id closed_on end_date]
      t.check_constraint "principal > 0", name: "loans_principal_positive"
      t.check_constraint "outstanding BETWEEN 0 AND principal", name: "loans_outstanding_within_principal"
    end

    create_table :loan_repayments do |t|
      t.references :society, null: false, foreign_key: true
      t.references :loan, null: false, foreign_key: true
      t.references :voucher, null: false, foreign_key: true
      t.date :paid_on, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.decimal :interest, precision: 14, scale: 2, null: false
      t.decimal :principal, precision: 14, scale: 2, null: false
      t.decimal :unpaid_interest, precision: 14, scale: 2, null: false, default: 0
      t.timestamps
      t.check_constraint "amount > 0 AND amount = interest + principal", name: "loan_repayments_amount_split"
    end
  end
end
