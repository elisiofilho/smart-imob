class TrackBrokerAccessChanges < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :session_version, :integer, default: 0, null: false

    create_table :broker_access_events do |t|
      t.references :broker, null: false, foreign_key: { to_table: :users }
      t.references :actor, null: false, foreign_key: { to_table: :users }
      t.boolean :active, null: false
      t.datetime :created_at, null: false
    end
  end
end
