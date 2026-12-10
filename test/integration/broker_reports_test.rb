require "test_helper"
require "csv"

class BrokerReportsTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  test "manager sees historical responsibility, inclusive dates and safe CSV output" do
    manager = create_test_user!(name: "Gestora", email: "manager@example.test", role: :manager, password: PASSWORD)
    broker = create_test_user!(name: "Isaque", email: "isaque@example.test", password: PASSWORD)
    another = create_test_user!(name: "Outro corretor", email: "outro@example.test", password: PASSWORD)
    day = Date.current - 2
    travel_to(day.end_of_day - 1.minute) do
      lead = Lead.new(name: "=Lead teste", phone: "00000000000", assignee: broker, received_at: day.beginning_of_day)
      lead.register!(manager)
      lead.record_first_contact!(broker, day.end_of_day - 2.minutes)
      lead.change_stage!(broker, "conversation", Time.current)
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
    get pdf_broker_report_path(broker, **filters)
    assert_response :forbidden

    broker.update!(active: false)
    post session_path, params: { email: manager.email, password: PASSWORD }
    get broker_reports_path
    assert_select "a[href=?]", broker_report_path(broker), text: "Ver relatório"

    get broker_report_path(broker, **filters)
    assert_response :success
    assert_select ".lead-history li", count: 3
    assert_select ".lead-history a", text: "=Lead teste", count: 3
    assert_select ".lead-history", text: /Gestora/
    assert_select "a[href=?]", pdf_broker_report_path(broker, **filters), text: "Exportar PDF"

    get pdf_broker_report_path(broker, **filters)
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_match(/attachment.*\.pdf/, response.headers["Content-Disposition"])
    assert response.body.start_with?("%PDF-")
    assert_match(%r{/Count 1\b}, response.body.b)

    get download_broker_report_path(broker, **filters)
    assert_response :success
    assert_equal "text/csv", response.media_type
    rows = CSV.parse(response.body.delete_prefix("\uFEFF"), col_sep: ";")
    assert_equal [ "Etapa alterada", "Primeiro contato", "Lead registrado" ], rows.drop(1).map { |row| row[2] }
    assert_equal [ "'=Lead teste" ], rows.drop(1).map { |row| row[1] }.uniq

    get broker_report_path(broker, start_on: "2026-02-30")
    assert_redirected_to broker_report_path(broker)
  end

  test "performance uses the new opportunities cohort and clips completed shifts to the period" do
    broker = create_test_user!(name: "Corretora", email: "performance@example.test", password: PASSWORD)
    day = Date.current - 2
    from = day.beginning_of_day
    travel_to(from + 5.hours) do
      previous = Lead.new(name: "Lead anterior", phone: "00000000001", received_at: from - 1.day)
      previous.register!(broker)
      previous.change_stage!(broker, "won", from + 1.hour)
      previous.lead_events.find_by!(kind: "registered").update!(occurred_at: from - 1.day)
      recent = Lead.new(name: "Novo lead", phone: "00000000002", received_at: from)
      recent.register!(broker)
      recent.change_stage!(broker, "won", from + 2.hours)
      shift = Shift.create!(broker: broker, mode: "on_site", started_at: from - 1.hour, ended_at: from + 3.hours)
      shift.service_sessions.create!(lead: recent, started_at: from + 1.hour, ended_at: from + 2.hours,
        outcome: "completed", active_milliseconds: 1_200_000)
      Shift.create!(broker: broker, mode: "remote", started_at: from + 4.hours)
    end

    events = LeadEvent.where(assignee: broker, occurred_at: from...(day + 1).beginning_of_day)
    metrics = BrokerReportMetrics.new(broker: broker, period: day..day, events: events)
    assert_equal 1, metrics.opportunities
    assert_equal 1, metrics.converted
    assert_equal 100.0, metrics.conversion_rate
    assert_equal 3.hours.to_i, metrics.shift_seconds_by_mode["on_site"]
    assert_equal 1, metrics.shifts_by_mode["remote"]
    assert_equal 1, metrics.open_shifts
    assert_equal 1, metrics.started_services
    assert_equal 1, metrics.finished_services
    assert_equal 20.minutes.to_i, metrics.active_service_seconds
  end
end
