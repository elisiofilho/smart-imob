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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_191050) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "broker_access_events", force: :cascade do |t|
    t.bigint "broker_id", null: false
    t.bigint "actor_id", null: false
    t.boolean "active", null: false
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_broker_access_events_on_actor_id"
    t.index ["broker_id"], name: "index_broker_access_events_on_broker_id"
  end

  create_table "developments", force: :cascade do |t|
    t.string "name", null: false
    t.string "location"
    t.string "unit_types"
    t.string "price_range"
    t.string "delivery_forecast"
    t.text "materials_url"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "address"
    t.string "builder_or_owner"
    t.boolean "delivered", default: false, null: false
    t.date "delivery_on"
    t.jsonb "materials_links", default: [], null: false
    t.check_constraint "NOT delivered OR delivery_on IS NULL", name: "developments_delivery_date_when_pending"
  end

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
    t.string "stage", default: "attempted_contact", null: false
    t.string "next_action"
    t.date "next_action_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "development_id"
    t.bigint "team_id"
    t.string "interest_type"
    t.string "origin"
    t.index ["assignee_id"], name: "index_leads_on_assignee_id"
    t.index ["development_id"], name: "index_leads_on_development_id"
    t.index ["team_id"], name: "index_leads_on_team_id"
    t.check_constraint "(next_action IS NULL) = (next_action_on IS NULL)", name: "leads_complete_next_action"
  end

  create_table "service_sessions", force: :cascade do |t|
    t.bigint "shift_id", null: false
    t.bigint "lead_id", null: false
    t.datetime "started_at", null: false
    t.datetime "active_since"
    t.datetime "ended_at"
    t.bigint "active_milliseconds", default: 0, null: false
    t.string "outcome"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lead_id"], name: "index_service_sessions_on_lead_id"
    t.index ["lead_id"], name: "index_services_on_open_lead", unique: true, where: "(ended_at IS NULL)"
    t.index ["shift_id"], name: "index_service_sessions_on_shift_id"
    t.index ["shift_id"], name: "index_services_on_open_shift", unique: true, where: "(ended_at IS NULL)"
  end

  create_table "shifts", force: :cascade do |t|
    t.bigint "broker_id", null: false
    t.string "mode", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["broker_id"], name: "index_shifts_on_broker_id"
    t.index ["broker_id"], name: "index_shifts_on_open_broker", unique: true, where: "(ended_at IS NULL)"
  end

  create_table "teams", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "manager_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["manager_id"], name: "index_teams_on_manager_id", unique: true, where: "(manager_id IS NOT NULL)"
    t.index ["name"], name: "index_teams_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "role", default: "broker", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "session_version", default: 0, null: false
    t.string "whatsapp_phone"
    t.string "creci_number"
    t.string "creci_state"
    t.date "started_on"
    t.bigint "team_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["team_id"], name: "index_users_on_team_id"
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying, 'supervisor'::character varying, 'manager'::character varying, 'broker'::character varying, 'sdr'::character varying]::text[])", name: "users_valid_role"
  end

  create_table "wiki_articles", force: :cascade do |t|
    t.string "title", null: false
    t.string "category"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "broker_access_events", "users", column: "actor_id"
  add_foreign_key "broker_access_events", "users", column: "broker_id"
  add_foreign_key "lead_events", "leads"
  add_foreign_key "lead_events", "users", column: "actor_id"
  add_foreign_key "lead_events", "users", column: "assignee_id"
  add_foreign_key "leads", "developments"
  add_foreign_key "leads", "teams"
  add_foreign_key "leads", "users", column: "assignee_id"
  add_foreign_key "service_sessions", "leads"
  add_foreign_key "service_sessions", "shifts"
  add_foreign_key "shifts", "users", column: "broker_id"
  add_foreign_key "teams", "users", column: "manager_id"
  add_foreign_key "users", "teams"
end
