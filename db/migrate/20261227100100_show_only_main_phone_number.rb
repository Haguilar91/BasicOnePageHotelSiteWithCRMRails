# The contact section listed every line the hotel has; it now lists one main
# number, the same one the structured data names: the line flagged for calls.
# Nothing is deleted. The WhatsApp buttons keep using their own line, and any
# number can be listed again from Avo > Teléfonos > "Mostrar en la página".
class ShowOnlyMainPhoneNumber < ActiveRecord::Migration[8.1]
  def up
    main = PhoneNumber.call_line or return

    main.update_columns(visible: true)
    PhoneNumber.where.not(id: main.id).update_all(visible: false)
  end

  def down
    # Which numbers were listed before isn't recorded.
  end
end
