class CreateSocieties < ActiveRecord::Migration[8.1]
  def change
    create_table :societies do |t|
      t.string  :name, null: false
      t.string  :code, null: false
      t.boolean :active, null: false, default: true
      t.text    :address
      t.string  :pincode
      t.string  :registration_number
      t.string  :phone
      t.string  :email
      t.integer :financial_year_start_month, null: false, default: 4
      t.date    :books_start_date, null: false
      t.decimal :loan_interest_rate, precision: 5, scale: 2, null: false, default: 12.0
      t.decimal :fd_loan_rate_premium, precision: 5, scale: 2, null: false, default: 2.0
      t.decimal :fd_loan_limit_percent, precision: 5, scale: 2, null: false, default: 90.0
      t.decimal :early_closure_rate_cut, precision: 5, scale: 2, null: false, default: 1.0
      t.decimal :share_money_amount, precision: 12, scale: 2, null: false, default: 0
      t.decimal :admission_fee, precision: 12, scale: 2, null: false, default: 0
      t.boolean :sample_data, null: false, default: false
      t.timestamps
    end
    add_index :societies, :code, unique: true
  end
end
