class CreateRolesAndUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.references :society, null: false, foreign_key: true
      t.string  :name, null: false
      t.text    :permissions, array: true, null: false, default: []
      t.boolean :system, null: false, default: false
      t.timestamps
    end
    add_index :roles, [ :society_id, :name ], unique: true

    create_table :users do |t|
      t.references :society, null: false, foreign_key: true
      t.references :role, null: false, foreign_key: true
      t.string   :username, null: false
      t.string   :password_digest, null: false
      t.boolean  :active, null: false, default: true
      t.boolean  :must_change_password, null: false, default: true
      t.datetime :last_sign_in_at
      t.timestamps
    end
    add_index :users, [ :society_id, :username ], unique: true
  end
end
