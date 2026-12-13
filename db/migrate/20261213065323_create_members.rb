class CreateMembers < ActiveRecord::Migration[8.1]
  def change
    create_table :members do |t|
      t.references :society, null: false, foreign_key: true
      t.string :member_number, null: false
      t.string :full_name, null: false
      t.string :guardian_name
      t.date :date_of_birth
      t.string :gender
      t.string :phone
      t.string :email
      t.text :address
      t.string :pincode
      t.string :aadhaar_number
      t.string :pan_number
      t.string :nominee_name
      t.string :nominee_relation
      t.date :joined_on, null: false
      t.string :status, null: false, default: "active"
      t.timestamps
    end

    add_index :members, %i[society_id member_number], unique: true
    add_index :members, %i[society_id aadhaar_number], unique: true, where: "aadhaar_number IS NOT NULL"
    add_index :members, %i[society_id pan_number], unique: true, where: "pan_number IS NOT NULL"
    add_index :members, %i[society_id phone]
    add_index :members, %i[society_id status]
  end
end
