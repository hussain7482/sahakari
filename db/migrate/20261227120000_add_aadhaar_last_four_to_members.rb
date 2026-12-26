class AddAadhaarLastFourToMembers < ActiveRecord::Migration[8.1]
  def up
    add_column :members, :aadhaar_last_four, :string
    add_index :members, %i[society_id aadhaar_last_four]
    Member.reset_column_information
    Member.where.not(aadhaar_number: nil).find_each do |member|
      member.update_column(:aadhaar_last_four, member.aadhaar_number.last(4))
    end
  end

  def down
    remove_column :members, :aadhaar_last_four
  end
end
