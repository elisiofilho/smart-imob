class CreateLeadPortfolio < ActiveRecord::Migration[8.1]
  def change
    create_table :leads do |t|
      t.string :name, null: false
      t.string :phone, null: false
      t.string :development_name
      t.references :assignee, foreign_key: { to_table: :users }
      t.datetime :received_at, null: false
      t.string :stage, null: false, default: "received"
      t.string :next_action
      t.date :next_action_on
      t.timestamps
    end

    create_table :lead_events do |t|
      t.references :lead, null: false, foreign_key: true
      t.references :actor, null: false, foreign_key: { to_table: :users }
      t.references :assignee, foreign_key: { to_table: :users }
      t.string :kind, null: false
      t.datetime :occurred_at, null: false
      t.jsonb :details, null: false, default: {}
      t.timestamps
    end

    add_index :lead_events, :lead_id, unique: true, where: "kind = 'first_contact'",
      name: "index_lead_events_on_unique_first_contact"
    add_check_constraint :leads, "(next_action IS NULL) = (next_action_on IS NULL)", name: "leads_complete_next_action"
  end
end
