class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :role, null: false, default: "broker"
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :users, :email, unique: true
    add_check_constraint :users, "role IN ('manager', 'broker')", name: "users_valid_role"
  end
end
