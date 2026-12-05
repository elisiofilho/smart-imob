# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_05_150000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "lead_events", force: :cascade do |t|
    t.bigint "lead_id", null: false
    t.bigint "actor_id", null: false
    t.bigint "assignee_id"
    t.string "kind", null: false
    t.datetime "occurred_at", null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_lead_events_on_actor_id"
    t.index ["assignee_id"], name: "index_lead_events_on_assignee_id"
    t.index ["lead_id"], name: "index_lead_events_on_lead_id"
    t.index ["lead_id"], name: "index_lead_events_on_unique_first_contact", unique: true, where: "((kind)::text = 'first_contact'::text)"
  end

  create_table "leads", force: :cascade do |t|
    t.string "name", null: false
    t.string "phone", null: false
    t.string "development_name"
    t.bigint "assignee_id"
    t.datetime "received_at", null: false
    t.string "stage", default: "received", null: false
    t.string "next_action"
    t.date "next_action_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignee_id"], name: "index_leads_on_assignee_id"
    t.check_constraint "(next_action IS NULL) = (next_action_on IS NULL)", name: "leads_complete_next_action"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "role", default: "broker", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['manager'::character varying, 'broker'::character varying]::text[])", name: "users_valid_role"
  end

  add_foreign_key "lead_events", "leads"
  add_foreign_key "lead_events", "users", column: "actor_id"
  add_foreign_key "lead_events", "users", column: "assignee_id"
  add_foreign_key "leads", "users", column: "assignee_id"
end
