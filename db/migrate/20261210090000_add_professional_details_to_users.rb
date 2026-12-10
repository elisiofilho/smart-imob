class AddProfessionalDetailsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :whatsapp_phone, :string
    add_column :users, :creci_number, :string
    add_column :users, :creci_state, :string
    add_column :users, :started_on, :date
  end
end
