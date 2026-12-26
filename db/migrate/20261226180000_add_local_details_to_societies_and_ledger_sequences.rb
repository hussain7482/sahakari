class AddLocalDetailsToSocietiesAndLedgerSequences < ActiveRecord::Migration[8.1]
  def up
    add_column :societies, :local_name, :string
    add_column :societies, :local_address, :text

    execute <<~SQL
      INSERT INTO number_sequences (society_id, prefix, last_value, created_at, updated_at)
      SELECT id, 'L', 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM societies
      ON CONFLICT (society_id, prefix) DO NOTHING
    SQL
  end

  def down
    execute "DELETE FROM number_sequences WHERE prefix = 'L'"
    remove_column :societies, :local_address
    remove_column :societies, :local_name
  end
end
