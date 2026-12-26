class CreateLoanApplications < ActiveRecord::Migration[8.1]
  def change
    create_table :loan_applications do |t|
      t.references :society, null: false, foreign_key: true, index: false
      t.references :member, null: false, foreign_key: true
      t.references :fixed_deposit, foreign_key: true
      t.references :loan, foreign_key: true, index: { unique: true }
      t.string :application_number, null: false
      t.string :status, null: false, default: "pending"
      t.string :loan_type, null: false
      t.decimal :amount, precision: 14, scale: 2, null: false
      t.integer :period_months, null: false
      t.decimal :annual_rate, precision: 5, scale: 2, null: false
      t.date :application_date, null: false
      t.string :purpose, null: false
      t.string :business_name
      t.string :community
      t.text :work_address
      t.decimal :monthly_income, precision: 14, scale: 2, null: false, default: 0
      t.decimal :family_income, precision: 14, scale: 2, null: false, default: 0
      t.decimal :monthly_expenses, precision: 14, scale: 2, null: false, default: 0
      t.decimal :eligible_amount, precision: 14, scale: 2, null: false, default: 0
      t.text :security
      t.text :report
      t.string :sanctioned_by
      t.date :sanctioned_on
      t.text :rejection_reason
      t.timestamps
      t.index %i[society_id application_number], unique: true
      t.index %i[society_id status]
    end

    create_table :loan_guarantors do |t|
      t.references :society, null: false, foreign_key: true
      t.references :loan_application, null: false, foreign_key: true
      t.references :member, foreign_key: true
      t.string :name, null: false
      t.string :phone
      t.text :address
      t.timestamps
    end
  end
end
