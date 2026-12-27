# Which room page (/habitaciones/<tipo>) a room belongs to. Existing rooms are
# classified from their Spanish name; editable in Avo afterwards.
class AddRoomTypeToRooms < ActiveRecord::Migration[8.1]
  def up
    add_column :rooms, :room_type, :string
    add_index :rooms, :room_type

    Room.reset_column_information
    Room.find_each { |room| room.update_columns(room_type: room.inferred_type) }
  end

  def down
    remove_column :rooms, :room_type
  end
end
