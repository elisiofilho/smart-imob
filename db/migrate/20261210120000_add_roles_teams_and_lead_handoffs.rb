class AddRolesTeamsAndLeadHandoffs < ActiveRecord::Migration[8.1]
  def up
    create_table :teams do |t|
      t.string :name, null: false
      t.references :manager, foreign_key: { to_table: :users }, index: false
      t.timestamps
    end
    add_index :teams, :name, unique: true

    add_reference :users, :team, foreign_key: true
    add_reference :leads, :team, foreign_key: true

    team_id = select_value("INSERT INTO teams (name, created_at, updated_at) VALUES ('Maison', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP) RETURNING id")
    execute "UPDATE users SET team_id = #{connection.quote(team_id)} WHERE role IN ('broker', 'sdr')"
    execute "UPDATE leads SET team_id = #{connection.quote(team_id)} WHERE team_id IS NULL"
    execute "UPDATE leads SET team_id = users.team_id FROM users WHERE leads.assignee_id = users.id AND leads.team_id IS NULL"
    add_index :teams, :manager_id, unique: true, where: "manager_id IS NOT NULL"

    remove_check_constraint :users, name: "users_valid_role"
    execute "UPDATE users SET role = 'admin' WHERE role = 'manager'"
    add_check_constraint :users, "role IN ('admin', 'supervisor', 'manager', 'broker', 'sdr')", name: "users_valid_role"
  end

  def down
    remove_check_constraint :users, name: "users_valid_role"
    execute "UPDATE users SET role = 'manager' WHERE role = 'admin'"
    add_check_constraint :users, "role IN ('manager', 'broker')", name: "users_valid_role"
    remove_reference :leads, :team, foreign_key: true
    remove_reference :users, :team, foreign_key: true
    drop_table :teams
  end
end
