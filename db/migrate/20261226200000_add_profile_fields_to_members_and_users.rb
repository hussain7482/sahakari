class AddProfileFieldsToMembersAndUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :name, :string

    change_table :members, bulk: true do |t|
      t.string :membership_type, null: false, default: "regular"
      t.string :marital_status
      t.string :alternate_phone
      t.string :occupation
      t.string :income_range
      t.string :village
      t.string :taluk
      t.string :district
      t.string :state
      t.string :voter_id_number
      t.string :ration_card_number
      t.string :bank_name
      t.string :bank_account_number
      t.string :bank_ifsc
      t.date :nominee_date_of_birth
      t.string :nominee_phone
      t.string :nominee_guardian_name
    end
  end
end
