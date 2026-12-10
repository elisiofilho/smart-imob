require "test_helper"
require "csv"

class BrokerReportsTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  test "manager sees historical responsibility, inclusive dates and safe CSV output" do
    manager = User.create!(name: "Gestora", email: "manager@example.test", role: :manager, password: PASSWORD)
    broker = User.create!(name: "Isaque", email: "isaque@example.test", password: PASSWORD)
    another = User.create!(name: "Outro corretor", email: "outro@example.test", password: PASSWORD)
    day = Date.current - 2
    travel_to(day.end_of_day - 1.minute) do
      lead = Lead.new(name: "=Lead teste", phone: "00000000000", assignee: broker, received_at: day.beginning_of_day)
      lead.register!(manager)
      lead.record_first_contact!(manager, day.end_of_day - 2.minutes)
      lead.change_stage!(manager, "conversation", Time.current)
      lead.assign!(manager, another)
    end
    travel_to((day + 1).beginning_of_day) do
      Lead.new(name: "Lead fora do período", phone: "00000000001", assignee: broker, received_at: Time.current).register!(manager)
    end

    filters = { start_on: day.iso8601, end_on: day.iso8601 }
    get broker_report_path(broker, **filters)
    assert_redirected_to new_session_path

    post session_path, params: { email: another.email, password: PASSWORD }
    get download_broker_report_path(broker, **filters)
    assert_response :forbidden

    broker.update!(active: false)
    post session_path, params: { email: manager.email, password: PASSWORD }
    get brokers_path
    assert_select "a[href=?]", broker_report_path(broker), text: "Ver relatório"

    get broker_report_path(broker, **filters)
    assert_response :success
    assert_select ".lead-history li", count: 3
    assert_select ".lead-history a", text: "=Lead teste", count: 3
    assert_select ".lead-history", text: /Gestora/

    get download_broker_report_path(broker, **filters)
    assert_response :success
    assert_equal "text/csv", response.media_type
    rows = CSV.parse(response.body.delete_prefix("\uFEFF"), col_sep: ";")
    assert_equal [ "Etapa alterada", "Primeiro contato", "Lead registrado" ], rows.drop(1).map { |row| row[2] }
    assert_equal [ "'=Lead teste" ], rows.drop(1).map { |row| row[1] }.uniq

    get broker_report_path(broker, start_on: "2026-02-30")
    assert_redirected_to broker_report_path(broker)
  end
end
