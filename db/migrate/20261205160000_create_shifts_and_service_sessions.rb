class CreateShiftsAndServiceSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :shifts do |t|
      t.references :broker, null: false, foreign_key: { to_table: :users }
      t.string :mode, null: false
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.timestamps
    end
    add_index :shifts, :broker_id, unique: true, where: "ended_at IS NULL", name: "index_shifts_on_open_broker"

    create_table :service_sessions do |t|
      t.references :shift, null: false, foreign_key: true
      t.references :lead, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :active_since
      t.datetime :ended_at
      t.bigint :active_milliseconds, null: false, default: 0
      t.string :outcome
      t.timestamps
    end
    add_index :service_sessions, :shift_id, unique: true, where: "ended_at IS NULL", name: "index_services_on_open_shift"
    add_index :service_sessions, :lead_id, unique: true, where: "ended_at IS NULL", name: "index_services_on_open_lead"
  end
end
