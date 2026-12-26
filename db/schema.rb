# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_27_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "fixed_deposits", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "member_id", null: false
    t.string "deposit_number", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "annual_rate", precision: 5, scale: 2, null: false
    t.decimal "early_closure_rate_cut", precision: 5, scale: 2, null: false
    t.integer "period_months", null: false
    t.date "start_date", null: false
    t.date "maturity_date", null: false
    t.decimal "maturity_amount", precision: 18, scale: 2, null: false
    t.date "closed_on"
    t.boolean "closed_early", default: false, null: false
    t.decimal "paid_interest", precision: 18, scale: 2
    t.decimal "paid_amount", precision: 18, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id"], name: "index_fixed_deposits_on_member_id"
    t.index ["society_id", "closed_on", "maturity_date"], name: "idx_on_society_id_closed_on_maturity_date_69bcbbbefd"
    t.index ["society_id", "deposit_number"], name: "index_fixed_deposits_on_society_id_and_deposit_number", unique: true
    t.check_constraint "amount > 0::numeric", name: "fixed_deposits_amount_positive"
  end

  create_table "ledgers", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.string "ledger_type", null: false
    t.string "subtype"
    t.boolean "system_locked", default: false, null: false
    t.decimal "opening_balance", precision: 14, scale: 2, default: "0.0", null: false
    t.boolean "manual_entry_allowed", default: false, null: false
    t.text "note"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["society_id", "code"], name: "index_ledgers_on_society_id_and_code", unique: true
    t.index ["society_id", "ledger_type"], name: "index_ledgers_on_society_id_and_ledger_type"
    t.index ["society_id", "subtype"], name: "index_ledgers_on_society_id_and_subtype"
    t.index ["society_id"], name: "index_ledgers_on_society_id"
  end

  create_table "loan_applications", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "member_id", null: false
    t.bigint "fixed_deposit_id"
    t.bigint "loan_id"
    t.string "application_number", null: false
    t.string "status", default: "pending", null: false
    t.string "loan_type", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.integer "period_months", null: false
    t.decimal "annual_rate", precision: 5, scale: 2, null: false
    t.date "application_date", null: false
    t.string "purpose", null: false
    t.string "business_name"
    t.string "community"
    t.text "work_address"
    t.decimal "monthly_income", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "family_income", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "monthly_expenses", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "eligible_amount", precision: 14, scale: 2, default: "0.0", null: false
    t.text "security"
    t.text "report"
    t.string "sanctioned_by"
    t.date "sanctioned_on"
    t.text "rejection_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fixed_deposit_id"], name: "index_loan_applications_on_fixed_deposit_id"
    t.index ["loan_id"], name: "index_loan_applications_on_loan_id", unique: true
    t.index ["member_id"], name: "index_loan_applications_on_member_id"
    t.index ["society_id", "application_number"], name: "index_loan_applications_on_society_id_and_application_number", unique: true
    t.index ["society_id", "status"], name: "index_loan_applications_on_society_id_and_status"
  end

  create_table "loan_guarantors", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "loan_application_id", null: false
    t.bigint "member_id"
    t.string "name", null: false
    t.string "phone"
    t.text "address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["loan_application_id"], name: "index_loan_guarantors_on_loan_application_id"
    t.index ["member_id"], name: "index_loan_guarantors_on_member_id"
    t.index ["society_id"], name: "index_loan_guarantors_on_society_id"
  end

  create_table "loan_repayments", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "loan_id", null: false
    t.bigint "voucher_id", null: false
    t.date "paid_on", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.decimal "interest", precision: 14, scale: 2, null: false
    t.decimal "principal", precision: 14, scale: 2, null: false
    t.decimal "unpaid_interest", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["loan_id"], name: "index_loan_repayments_on_loan_id"
    t.index ["society_id"], name: "index_loan_repayments_on_society_id"
    t.index ["voucher_id"], name: "index_loan_repayments_on_voucher_id"
    t.check_constraint "amount > 0::numeric AND amount = (interest + principal)", name: "loan_repayments_amount_split"
  end

  create_table "loans", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "member_id", null: false
    t.bigint "fixed_deposit_id"
    t.string "loan_number", null: false
    t.string "loan_type", null: false
    t.decimal "principal", precision: 14, scale: 2, null: false
    t.decimal "annual_rate", precision: 5, scale: 2, null: false
    t.integer "period_months", null: false
    t.decimal "emi", precision: 14, scale: 2, null: false
    t.date "start_date", null: false
    t.date "end_date", null: false
    t.decimal "outstanding", precision: 14, scale: 2, null: false
    t.decimal "unpaid_interest", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "total_repaid", precision: 18, scale: 2, default: "0.0", null: false
    t.date "interest_paid_until", null: false
    t.date "closed_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fixed_deposit_id"], name: "index_loans_on_fixed_deposit_id", unique: true, where: "(closed_on IS NULL)"
    t.index ["member_id"], name: "index_loans_on_member_id"
    t.index ["society_id", "closed_on", "end_date"], name: "index_loans_on_society_id_and_closed_on_and_end_date"
    t.index ["society_id", "loan_number"], name: "index_loans_on_society_id_and_loan_number", unique: true
    t.check_constraint "outstanding >= 0::numeric AND outstanding <= principal", name: "loans_outstanding_within_principal"
    t.check_constraint "principal > 0::numeric", name: "loans_principal_positive"
  end

  create_table "member_vouchers", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "member_id", null: false
    t.bigint "account_ledger_id", null: false
    t.bigint "pay_ledger_id", null: false
    t.bigint "posted_voucher_id"
    t.string "voucher_number", null: false
    t.string "voucher_type", null: false
    t.string "status", default: "pending", null: false
    t.date "voucher_date", null: false
    t.date "paid_on"
    t.string "account_number"
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.jsonb "notes", default: {}, null: false
    t.string "cheque_number"
    t.string "narration"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_ledger_id"], name: "index_member_vouchers_on_account_ledger_id"
    t.index ["member_id"], name: "index_member_vouchers_on_member_id"
    t.index ["pay_ledger_id"], name: "index_member_vouchers_on_pay_ledger_id"
    t.index ["posted_voucher_id"], name: "index_member_vouchers_on_posted_voucher_id"
    t.index ["society_id", "paid_on"], name: "index_member_vouchers_on_society_id_and_paid_on"
    t.index ["society_id", "voucher_date"], name: "index_member_vouchers_on_society_id_and_voucher_date"
    t.index ["society_id", "voucher_number"], name: "index_member_vouchers_on_society_id_and_voucher_number", unique: true
    t.check_constraint "amount > 0::numeric", name: "member_vouchers_amount_positive"
  end

  create_table "members", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.string "member_number", null: false
    t.string "full_name", null: false
    t.string "guardian_name"
    t.date "date_of_birth"
    t.string "gender"
    t.string "phone"
    t.string "email"
    t.text "address"
    t.string "pincode"
    t.string "aadhaar_number"
    t.string "pan_number"
    t.string "nominee_name"
    t.string "nominee_relation"
    t.date "joined_on", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "membership_type", default: "regular", null: false
    t.string "marital_status"
    t.string "alternate_phone"
    t.string "occupation"
    t.string "income_range"
    t.string "village"
    t.string "taluk"
    t.string "district"
    t.string "state"
    t.string "voter_id_number"
    t.string "ration_card_number"
    t.string "bank_name"
    t.string "bank_account_number"
    t.string "bank_ifsc"
    t.date "nominee_date_of_birth"
    t.string "nominee_phone"
    t.string "nominee_guardian_name"
    t.string "aadhaar_last_four"
    t.index ["society_id", "aadhaar_last_four"], name: "index_members_on_society_id_and_aadhaar_last_four"
    t.index ["society_id", "aadhaar_number"], name: "index_members_on_society_id_and_aadhaar_number", unique: true, where: "(aadhaar_number IS NOT NULL)"
    t.index ["society_id", "member_number"], name: "index_members_on_society_id_and_member_number", unique: true
    t.index ["society_id", "pan_number"], name: "index_members_on_society_id_and_pan_number", unique: true, where: "(pan_number IS NOT NULL)"
    t.index ["society_id", "phone"], name: "index_members_on_society_id_and_phone"
    t.index ["society_id", "status"], name: "index_members_on_society_id_and_status"
    t.index ["society_id"], name: "index_members_on_society_id"
  end

  create_table "number_sequences", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.string "prefix", null: false
    t.bigint "last_value", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["society_id", "prefix"], name: "index_number_sequences_on_society_id_and_prefix", unique: true
    t.index ["society_id"], name: "index_number_sequences_on_society_id"
  end

  create_table "platform_admins", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_platform_admins_on_email", unique: true
  end

  create_table "rate_slabs", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.string "deposit_type", null: false
    t.integer "period_months", null: false
    t.decimal "annual_rate", precision: 5, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["society_id", "deposit_type", "period_months"], name: "index_rate_slabs_unique_period", unique: true
    t.index ["society_id"], name: "index_rate_slabs_on_society_id"
  end

  create_table "recurring_deposit_installments", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "recurring_deposit_id", null: false
    t.bigint "voucher_id", null: false
    t.integer "number", null: false
    t.date "paid_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recurring_deposit_id", "number"], name: "index_rd_installments_on_deposit_and_number", unique: true
    t.index ["society_id"], name: "index_recurring_deposit_installments_on_society_id"
    t.index ["voucher_id"], name: "index_recurring_deposit_installments_on_voucher_id"
  end

  create_table "recurring_deposits", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "member_id", null: false
    t.string "deposit_number", null: false
    t.decimal "monthly_amount", precision: 14, scale: 2, null: false
    t.decimal "annual_rate", precision: 5, scale: 2, null: false
    t.decimal "early_closure_rate_cut", precision: 5, scale: 2, null: false
    t.integer "period_months", null: false
    t.integer "paid_count", default: 0, null: false
    t.date "start_date", null: false
    t.date "maturity_date", null: false
    t.decimal "maturity_amount", precision: 18, scale: 2, null: false
    t.date "closed_on"
    t.boolean "closed_early", default: false, null: false
    t.decimal "paid_interest", precision: 18, scale: 2
    t.decimal "paid_amount", precision: 18, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["member_id"], name: "index_recurring_deposits_on_member_id"
    t.index ["society_id", "closed_on", "maturity_date"], name: "idx_on_society_id_closed_on_maturity_date_cc3fdaf257"
    t.index ["society_id", "deposit_number"], name: "index_recurring_deposits_on_society_id_and_deposit_number", unique: true
    t.check_constraint "monthly_amount > 0::numeric", name: "recurring_deposits_amount_positive"
    t.check_constraint "paid_count >= 0 AND paid_count <= period_months", name: "recurring_deposits_paid_count_in_period"
  end

  create_table "roles", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.string "name", null: false
    t.text "permissions", default: [], null: false, array: true
    t.boolean "system", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["society_id", "name"], name: "index_roles_on_society_id_and_name", unique: true
    t.index ["society_id"], name: "index_roles_on_society_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.string "authenticatable_type", null: false
    t.bigint "authenticatable_id", null: false
    t.string "token_digest", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "last_used_at", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["authenticatable_type", "authenticatable_id"], name: "index_sessions_on_authenticatable"
    t.index ["expires_at"], name: "index_sessions_on_expires_at"
    t.index ["token_digest"], name: "index_sessions_on_token_digest", unique: true
  end

  create_table "societies", force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.boolean "active", default: true, null: false
    t.text "address"
    t.string "pincode"
    t.string "registration_number"
    t.string "phone"
    t.string "email"
    t.integer "financial_year_start_month", default: 4, null: false
    t.date "books_start_date", null: false
    t.decimal "loan_interest_rate", precision: 5, scale: 2, default: "12.0", null: false
    t.decimal "fd_loan_rate_premium", precision: 5, scale: 2, default: "2.0", null: false
    t.decimal "fd_loan_limit_percent", precision: 5, scale: 2, default: "90.0", null: false
    t.decimal "early_closure_rate_cut", precision: 5, scale: 2, default: "1.0", null: false
    t.decimal "share_money_amount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "admission_fee", precision: 12, scale: 2, default: "0.0", null: false
    t.boolean "sample_data", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "local_name"
    t.text "local_address"
    t.index ["code"], name: "index_societies_on_code", unique: true
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "role_id", null: false
    t.string "username", null: false
    t.string "password_digest", null: false
    t.boolean "active", default: true, null: false
    t.boolean "must_change_password", default: true, null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.index ["role_id"], name: "index_users_on_role_id"
    t.index ["society_id", "username"], name: "index_users_on_society_id_and_username", unique: true
    t.index ["society_id"], name: "index_users_on_society_id"
  end

  create_table "voucher_entries", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "voucher_id", null: false
    t.bigint "ledger_id", null: false
    t.decimal "debit", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "credit", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ledger_id"], name: "index_voucher_entries_on_ledger_id"
    t.index ["society_id"], name: "index_voucher_entries_on_society_id"
    t.index ["voucher_id"], name: "index_voucher_entries_on_voucher_id"
    t.check_constraint "debit > 0::numeric AND credit = 0::numeric OR credit > 0::numeric AND debit = 0::numeric", name: "voucher_entries_one_sided"
  end

  create_table "vouchers", force: :cascade do |t|
    t.bigint "society_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "reversal_of_id"
    t.string "voucher_number", null: false
    t.string "kind", null: false
    t.date "voucher_date", null: false
    t.string "narration", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source_type"
    t.bigint "source_id"
    t.bigint "member_id"
    t.index ["created_by_id"], name: "index_vouchers_on_created_by_id"
    t.index ["member_id"], name: "index_vouchers_on_member_id"
    t.index ["reversal_of_id"], name: "index_vouchers_on_reversal_of_id", unique: true
    t.index ["society_id", "voucher_date", "id"], name: "index_vouchers_on_society_id_and_voucher_date_and_id"
    t.index ["society_id", "voucher_number"], name: "index_vouchers_on_society_id_and_voucher_number", unique: true
    t.index ["source_type", "source_id"], name: "index_vouchers_on_source"
    t.check_constraint "amount > 0::numeric", name: "vouchers_amount_positive"
  end

  add_foreign_key "fixed_deposits", "members"
  add_foreign_key "fixed_deposits", "societies"
  add_foreign_key "ledgers", "societies"
  add_foreign_key "loan_applications", "fixed_deposits"
  add_foreign_key "loan_applications", "loans"
  add_foreign_key "loan_applications", "members"
  add_foreign_key "loan_applications", "societies"
  add_foreign_key "loan_guarantors", "loan_applications"
  add_foreign_key "loan_guarantors", "members"
  add_foreign_key "loan_guarantors", "societies"
  add_foreign_key "loan_repayments", "loans"
  add_foreign_key "loan_repayments", "societies"
  add_foreign_key "loan_repayments", "vouchers"
  add_foreign_key "loans", "fixed_deposits"
  add_foreign_key "loans", "members"
  add_foreign_key "loans", "societies"
  add_foreign_key "member_vouchers", "ledgers", column: "account_ledger_id"
  add_foreign_key "member_vouchers", "ledgers", column: "pay_ledger_id"
  add_foreign_key "member_vouchers", "members"
  add_foreign_key "member_vouchers", "societies"
  add_foreign_key "member_vouchers", "vouchers", column: "posted_voucher_id"
  add_foreign_key "members", "societies"
  add_foreign_key "number_sequences", "societies"
  add_foreign_key "rate_slabs", "societies"
  add_foreign_key "recurring_deposit_installments", "recurring_deposits"
  add_foreign_key "recurring_deposit_installments", "societies"
  add_foreign_key "recurring_deposit_installments", "vouchers"
  add_foreign_key "recurring_deposits", "members"
  add_foreign_key "recurring_deposits", "societies"
  add_foreign_key "roles", "societies"
  add_foreign_key "users", "roles"
  add_foreign_key "users", "societies"
  add_foreign_key "voucher_entries", "ledgers"
  add_foreign_key "voucher_entries", "societies"
  add_foreign_key "voucher_entries", "vouchers"
  add_foreign_key "vouchers", "members"
  add_foreign_key "vouchers", "societies"
  add_foreign_key "vouchers", "users", column: "created_by_id"
  add_foreign_key "vouchers", "vouchers", column: "reversal_of_id"
end
