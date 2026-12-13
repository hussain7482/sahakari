class CreateSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :sessions do |t|
      t.references :authenticatable, polymorphic: true, null: false   # User or PlatformAdmin
      t.string   :token_digest, null: false                           # SHA-256 of the token; the token itself is never stored
      t.string   :ip_address
      t.string   :user_agent
      t.datetime :last_used_at, null: false
      t.datetime :expires_at, null: false                             # absolute limit, whatever the activity
      t.timestamps
    end
    add_index :sessions, :token_digest, unique: true
    add_index :sessions, :expires_at
  end
end
