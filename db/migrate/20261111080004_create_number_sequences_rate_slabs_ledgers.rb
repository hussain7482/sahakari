class CreateNumberSequencesRateSlabsLedgers < ActiveRecord::Migration[8.1]
  def change
    create_table :number_sequences do |t|
      t.references :society, null: false, foreign_key: true
      t.string :prefix, null: false
      t.bigint :last_value, null: false, default: 0
      t.timestamps
    end
    add_index :number_sequences, [ :society_id, :prefix ], unique: true

    create_table :rate_slabs do |t|
      t.references :society, null: false, foreign_key: true
      t.string  :deposit_type, null: false
      t.integer :period_months, null: false
      t.decimal :annual_rate, precision: 5, scale: 2, null: false
      t.timestamps
    end
    add_index :rate_slabs, [ :society_id, :deposit_type, :period_months ], unique: true, name: "index_rate_slabs_unique_period"

    create_table :ledgers do |t|
      t.references :society, null: false, foreign_key: true
      t.string  :code, null: false
      t.string  :name, null: false
      t.string  :ledger_type, null: false
      t.string  :subtype
      t.boolean :system_locked, null: false, default: false
      t.decimal :opening_balance, precision: 14, scale: 2, null: false, default: 0
      t.boolean :manual_entry_allowed, null: false, default: false
      t.text    :note
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :ledgers, [ :society_id, :code ], unique: true
    add_index :ledgers, [ :society_id, :ledger_type ]
    add_index :ledgers, [ :society_id, :subtype ]
  end
end
