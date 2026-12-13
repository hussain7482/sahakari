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

ActiveRecord::Schema[8.1].define(version: 2026_12_13_065323) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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
    t.index ["code"], name: "index_societies_on_code", unique: true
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
    t.index ["role_id"], name: "index_users_on_role_id"
    t.index ["society_id", "username"], name: "index_users_on_society_id_and_username", unique: true
    t.index ["society_id"], name: "index_users_on_society_id"
  end

  add_foreign_key "ledgers", "societies"
  add_foreign_key "members", "societies"
  add_foreign_key "number_sequences", "societies"
  add_foreign_key "rate_slabs", "societies"
  add_foreign_key "roles", "societies"
  add_foreign_key "users", "roles"
  add_foreign_key "users", "societies"
end
